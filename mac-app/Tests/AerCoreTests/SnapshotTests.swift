import XCTest
@testable import AerCore

final class SnapshotTests: XCTestCase {
    /// Midnight in Bucharest (UTC+2), 27 December 2026.
    let midnight = 1_798_322_400

    func forecast(aqi: [Double?], extra: [String: [Double?]] = [:], start: Int? = nil, zone: String? = nil) throws -> Forecast {
        var hourly: [String: Any] = ["time": aqi.indices.map { (start ?? midnight) + $0 * 3600 },
                                     "european_aqi": aqi.map { $0 as Any? ?? NSNull() }]
        for (k, v) in extra { hourly[k] = v.map { $0 as Any? ?? NSNull() } }
        var reply: [String: Any] = ["utc_offset_seconds": 7200, "hourly": hourly]
        reply["timezone"] = zone
        let data = try JSONSerialization.data(withJSONObject: reply)
        return try JSONDecoder().decode(Forecast.self, from: data)
    }

    func at(_ hour: Int, _ minute: Int = 0) -> Date {
        Date(timeIntervalSince1970: Double(midnight + hour * 3600 + minute * 60))
    }

    func testAirLevelBoundaries() {
        XCTAssertEqual([0, 19.9, 20, 40, 60, 80, 100, 101].map { AirLevel(index: $0) },
                       [.good, .good, .fair, .moderate, .poor, .veryPoor, .veryPoor, .extremelyPoor])
    }

    func testPollenThresholdsMatchMeteoSwiss() {
        XCTAssertEqual([0.4, 1, 5.4, 6, 10, 11, 39, 40].map { Pollen.ragweed.level(dailyMean: $0) },
                       [.none, .low, .low, .moderate, .moderate, .high, .high, .veryHigh])
        XCTAssertEqual(Pollen.birch.level(dailyMean: 67.9), .moderate)
        XCTAssertEqual(Pollen.mugwort.level(dailyMean: 14), .moderate)
        XCTAssertEqual(Pollen.grass.level(dailyMean: 150), .veryHigh)
    }

    func testUsesTheCurrentHourAndMainPollutant() throws {
        let f = try forecast(aqi: [10, 52, 52], extra: [
            "pm10": [1, 44.6, 1], "european_aqi_pm10": [1, 40, 1],
            "pm2_5": [1, 35.9, 1], "european_aqi_pm2_5": [1, 52, 1]])
        let s = try XCTUnwrap(Snapshot(f, now: at(1, 59), allergies: []))
        XCTAssertEqual(s.index, 52)
        XCTAssertEqual(s.main?.pollutant, .pm25)
        XCTAssertEqual(s.main?.value, 35.9)
    }

    func testOldForecastGivesNoSnapshot() throws {
        XCTAssertNil(Snapshot(try forecast(aqi: [10, 20]), now: at(2, 1), allergies: []))
    }

    func testTrend() throws {
        let worse = Snapshot(try forecast(aqi: [52, 60, 94, 70]), now: at(0), allergies: [])
        XCTAssertEqual(worse?.trend, .worse(index: 94, at: at(2)))
        let better = Snapshot(try forecast(aqi: [52, 50, 30]), now: at(0), allergies: [])
        XCTAssertEqual(better?.trend, .better(index: 30, at: at(2)))
        XCTAssertEqual(Snapshot(try forecast(aqi: [52, 55, 50]), now: at(0), allergies: [])?.trend, .steady)
        XCTAssertEqual(Snapshot(try forecast(aqi: [52]), now: at(0), allergies: [])?.trend, .steady)
    }

    func testPollenUsesLocalDaysAndSkipsIncompleteOnes() throws {
        let ragweed: [Double?] = Array(repeating: 12, count: 24) + Array(repeating: 40, count: 24)
            + Array(repeating: 99, count: 5) + Array(repeating: nil, count: 19)
        let f = try forecast(aqi: Array(repeating: 30, count: 72), extra: ["ragweed_pollen": ragweed])
        let s = try XCTUnwrap(Snapshot(f, now: at(23, 30), allergies: [.ragweed]))
        XCTAssertEqual(s.pollen.first?.days.map(\.level), [.high, .veryHigh])
        XCTAssertEqual(s.pollenAlarm?.pollen, .ragweed)
        XCTAssertEqual(s.alert?.title, "Ambrozie: nivel ridicat azi")
    }

    func testOnlyChosenAllergiesRaiseAlerts() throws {
        let f = try forecast(aqi: Array(repeating: 30, count: 24),
                             extra: ["ragweed_pollen": Array(repeating: 99, count: 24)])
        let s = try XCTUnwrap(Snapshot(f, now: at(8), allergies: [.birch]))
        XCTAssertNil(s.pollenAlarm)
        XCTAssertNil(s.alert)
        XCTAssertEqual(s.pollen.first?.days, [])
    }

    func testAirAlertLooksOnlyAtTheRestOfToday() throws {
        var aqi: [Double?] = Array(repeating: 30, count: 48)
        aqi[3] = 90; aqi[30] = 90
        XCTAssertNil(Snapshot(try forecast(aqi: aqi), now: at(8), allergies: [])?.alert)
        aqi[20] = 72
        XCTAssertEqual(Snapshot(try forecast(aqi: aqi), now: at(8), allergies: [])?.alert?.title, "Aer slab azi")
    }

    func testTomorrowIsNeverShownAsToday() throws {
        let f = try forecast(aqi: Array(repeating: 30, count: 48),
                             extra: ["ragweed_pollen": Array(repeating: nil, count: 24) + Array(repeating: 99, count: 24)])
        let s = try XCTUnwrap(Snapshot(f, now: at(8), allergies: [.ragweed]))
        XCTAssertNil(s.pollen.first?.today)
        XCTAssertEqual(s.pollen.first?.days.map(\.level), [.veryHigh])
        XCTAssertNil(s.alert)
    }

    func testDaysFollowTheClockChange() throws {
        // 28 March 2027 has 23 hours in Bucharest; the reply still carries the offset from before the change.
        let start = 1_806_184_800
        let f = try forecast(aqi: Array(repeating: 30, count: 72),
                             extra: ["birch_pollen": Array(repeating: 5, count: 23) + Array(repeating: 100, count: 49)],
                             start: start, zone: "Europe/Bucharest")
        let s = try XCTUnwrap(Snapshot(f, now: Date(timeIntervalSince1970: Double(start + 10 * 3600)), allergies: [.birch]))
        XCTAssertEqual(s.pollen.first?.today?.mean, 5)
        XCTAssertEqual(s.pollen.first?.days.dropFirst().first?.date, Date(timeIntervalSince1970: Double(start + 23 * 3600)))
        XCTAssertEqual(s.timeZone.identifier, "Europe/Bucharest")
    }

    func testCacheRoundTrip() throws {
        let f = try forecast(aqi: [10, nil, 20], zone: "Europe/Bucharest")
        XCTAssertEqual(try JSONDecoder().decode(Forecast.self, from: JSONEncoder().encode(f)), f)
    }

    func testLocationIsRoundedBeforeSending() {
        let url = OpenMeteo.forecastURL(for: Place(name: "x", latitude: 44.43678, longitude: 26.10291)).absoluteString
        XCTAssertTrue(url.contains("latitude=44.4&longitude=26.1&"))
    }
}

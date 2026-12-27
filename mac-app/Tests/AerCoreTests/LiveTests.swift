import XCTest
@testable import AerCore

/// Runs only with AER_LIVE=1, because it needs the network.
final class LiveTests: XCTestCase {
    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["AER_LIVE"] == "1")
    }

    func testSearchThenForecast() async throws {
        let places = try await OpenMeteo.search("Bucuresti")
        let city = try XCTUnwrap(places.first)
        XCTAssertEqual(city.name, "București")
        let f = try await OpenMeteo.forecast(for: city)
        let s = try XCTUnwrap(Snapshot(f, now: Date(), allergies: Set(Pollen.allCases)))
        XCTAssertEqual(s.readings.count, 5)
        XCTAssertTrue(s.pollen.allSatisfy { $0.days.count >= 3 })
    }

    func testPlaceOutsideEuropeHasAirButNoPollen() async throws {
        let f = try await OpenMeteo.forecast(for: Place(name: "New York", latitude: 40.7, longitude: -74))
        let s = try XCTUnwrap(Snapshot(f, now: Date(), allergies: [.ragweed]))
        XCTAssertEqual(s.pollen.first?.days, [])
    }

    func testUnknownCityGivesNoResults() async throws {
        let places = try await OpenMeteo.search("zzqxqzz")
        XCTAssertTrue(places.isEmpty)
    }
}

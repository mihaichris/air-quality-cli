import AerCore
import XCTest
@testable import Aer

final class StoreTests: XCTestCase {
    @MainActor
    func testChangingThePlaceForgetsTheSavedForecast() throws {
        let suite = "aer-test-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date(timeIntervalSince1970: 1_798_322_400)
        let reply = #"{"utc_offset_seconds":7200,"timezone":"Europe/Bucharest","hourly":{"time":[1798322400],"european_aqi":[85]}}"#
        defaults.set(Data(reply.utf8), forKey: "forecast")
        defaults.set(now, forKey: "fetchedAt")
        defaults.set(try JSONEncoder().encode(Place(name: "București", latitude: 44.4, longitude: 26.1)), forKey: "place")

        let store = Store(defaults: defaults, clock: { now })
        XCTAssertEqual(store.snapshot?.index, 85)
        store.choose(Place(name: "Paris", latitude: 48.9, longitude: 2.4))
        XCTAssertNil(store.snapshot)

        let relaunched = Store(defaults: defaults, clock: { now })
        XCTAssertEqual(relaunched.place?.name, "Paris")
        XCTAssertNil(relaunched.snapshot)
        XCTAssertNil(relaunched.fetchedAt)
    }
}

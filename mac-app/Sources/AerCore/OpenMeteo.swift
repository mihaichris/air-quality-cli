import Foundation

public struct Place: Codable, Equatable, Identifiable, Sendable {
    public let name: String
    public let region: String?
    public let latitude: Double
    public let longitude: Double
    public var id: String { "\(latitude),\(longitude)" }

    public init(name: String, region: String? = nil, latitude: Double, longitude: Double) {
        self.name = name
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
    }

    /// 0.1° is about 11 km, the resolution of the European model.
    public var rounded: Place {
        Place(name: name, region: region, latitude: (latitude * 10).rounded() / 10, longitude: (longitude * 10).rounded() / 10)
    }
}

public enum OpenMeteo {
    /// Coordinates are rounded to 0.1° (about 11 km, the European model's resolution),
    /// so Open-Meteo never receives the exact position.
    public static func forecastURL(for place: Place) -> URL {
        let names = ["european_aqi"] + Pollutant.allCases.flatMap { [$0.rawValue, $0.indexName] }
            + Pollen.allCases.map(\.apiName)
        var c = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        c.queryItems = [
            .init(name: "latitude", value: rounded(place.latitude)),
            .init(name: "longitude", value: rounded(place.longitude)),
            .init(name: "hourly", value: names.joined(separator: ",")),
            .init(name: "timezone", value: "auto"),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "forecast_days", value: "5"),
        ]
        return c.url!
    }

    static func rounded(_ x: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), x)
    }

    public static func forecast(for place: Place) async throws -> Forecast {
        try JSONDecoder().decode(Forecast.self, from: try await get(forecastURL(for: place)))
    }

    public static func search(_ text: String) async throws -> [Place] {
        struct Reply: Decodable {
            struct Hit: Decodable {
                let name: String, latitude: Double, longitude: Double
                let admin1: String?, country: String?
            }
            let results: [Hit]?
        }
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: text), .init(name: "count", value: "5"),
                        .init(name: "language", value: "ro")]
        let reply = try JSONDecoder().decode(Reply.self, from: try await get(c.url!))
        return (reply.results ?? []).map {
            Place(name: $0.name,
                  region: [$0.admin1, $0.country].compactMap { $0 }.joined(separator: ", "),
                  latitude: $0.latitude, longitude: $0.longitude)
        }
    }

    private static func get(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 20))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}

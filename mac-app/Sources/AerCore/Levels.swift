import Foundation

/// European Air Quality Index bands, as documented by Open-Meteo.
public enum AirLevel: Int, Comparable, CaseIterable, Sendable {
    case good, fair, moderate, poor, veryPoor, extremelyPoor

    public init(index: Double) {
        switch index {
        case ..<20: self = .good
        case ..<40: self = .fair
        case ..<60: self = .moderate
        case ..<80: self = .poor
        case ...100: self = .veryPoor
        default: self = .extremelyPoor
        }
    }

    public var name: String {
        switch self {
        case .good: "Bun"
        case .fair: "Acceptabil"
        case .moderate: "Moderat"
        case .poor: "Slab"
        case .veryPoor: "Foarte slab"
        case .extremelyPoor: "Extrem de slab"
        }
    }

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

public enum PollenLevel: Int, Comparable, Sendable {
    case none, low, moderate, high, veryHigh

    public var name: String {
        switch self {
        case .none: "fără polen"
        case .low: "scăzut"
        case .moderate: "moderat"
        case .high: "ridicat"
        case .veryHigh: "foarte ridicat"
        }
    }

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

public enum Pollen: String, CaseIterable, Codable, Identifiable, Sendable {
    case ragweed, mugwort, grass, birch, alder

    public var id: String { rawValue }
    public var apiName: String { rawValue + "_pollen" }

    public var name: String {
        switch self {
        case .ragweed: "Ambrozie"
        case .mugwort: "Pelin"
        case .grass: "Iarbă"
        case .birch: "Mesteacăn"
        case .alder: "Arin"
        }
    }

    /// MeteoSwiss load classes for the daily mean, in grains/m³.
    var thresholds: (moderate: Double, high: Double, veryHigh: Double) {
        switch self {
        case .ragweed: (6, 11, 40)
        case .mugwort: (6, 15, 50)
        case .grass: (20, 50, 150)
        case .birch: (11, 70, 300)
        case .alder: (11, 70, 250)
        }
    }

    public func level(dailyMean: Double) -> PollenLevel {
        let value = dailyMean.rounded()
        let t = thresholds
        if value >= t.veryHigh { return .veryHigh }
        if value >= t.high { return .high }
        if value >= t.moderate { return .moderate }
        return value >= 1 ? .low : .none
    }
}

public enum Pollutant: String, CaseIterable, Sendable {
    case pm25 = "pm2_5"
    case pm10
    case nitrogenDioxide = "nitrogen_dioxide"
    case ozone
    case sulphurDioxide = "sulphur_dioxide"

    public var indexName: String { "european_aqi_" + rawValue }

    public var shortName: String {
        switch self {
        case .pm25: "PM2.5"
        case .pm10: "PM10"
        case .nitrogenDioxide: "NO₂"
        case .ozone: "Ozon"
        case .sulphurDioxide: "SO₂"
        }
    }

    public var longName: String {
        switch self {
        case .pm25: "Particule fine PM2.5"
        case .pm10: "Particule PM10"
        case .nitrogenDioxide: "Dioxid de azot"
        case .ozone: "Ozon"
        case .sulphurDioxide: "Dioxid de sulf"
        }
    }
}

import Foundation

/// An Open-Meteo reply: UTC hours and one series per variable.
public struct Forecast: Codable, Equatable, Sendable {
    public let utcOffset: Int
    public let zoneName: String?
    public let times: [Int]
    public let series: [String: [Double?]]

    enum CodingKeys: String, CodingKey { case hourly, utcOffset = "utc_offset_seconds", zoneName = "timezone" }

    struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    public init(from decoder: Decoder) throws {
        let root = try decoder.container(keyedBy: CodingKeys.self)
        utcOffset = try root.decode(Int.self, forKey: .utcOffset)
        zoneName = try root.decodeIfPresent(String.self, forKey: .zoneName)
        let hourly = try root.nestedContainer(keyedBy: Key.self, forKey: .hourly)
        times = try hourly.decode([Int].self, forKey: Key("time"))
        var all: [String: [Double?]] = [:]
        for key in hourly.allKeys where key.stringValue != "time" {
            all[key.stringValue] = try hourly.decode([Double?].self, forKey: key)
        }
        series = all
    }

    public func encode(to encoder: Encoder) throws {
        var root = encoder.container(keyedBy: CodingKeys.self)
        try root.encode(utcOffset, forKey: .utcOffset)
        try root.encodeIfPresent(zoneName, forKey: .zoneName)
        var hourly = root.nestedContainer(keyedBy: Key.self, forKey: .hourly)
        try hourly.encode(times, forKey: Key("time"))
        for (name, values) in series { try hourly.encode(values, forKey: Key(name)) }
    }

    /// The hour that contains `now`, or nil when the forecast no longer covers it.
    func index(at now: Date) -> Int? {
        let t = Int(now.timeIntervalSince1970)
        guard let i = times.lastIndex(where: { $0 <= t }), t - times[i] < 3600 else { return nil }
        return i
    }

    func value(_ name: String, _ i: Int) -> Double? {
        guard let s = series[name], s.indices.contains(i) else { return nil }
        return s[i]
    }

    /// The offset is only right for the day of the request, so the named zone comes first.
    var timeZone: TimeZone {
        zoneName.flatMap(TimeZone.init(identifier:)) ?? TimeZone(secondsFromGMT: utcOffset) ?? .gmt
    }

    /// The hours of the local day that starts `offset` days after the one containing `now`.
    func day(_ offset: Int, from now: Date) -> (start: Date, hours: [Int]) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)
        let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: today)!)
        let end = calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset + 1, to: today)!)
        let range = Int(start.timeIntervalSince1970) ..< Int(end.timeIntervalSince1970)
        return (start, times.indices.filter { range.contains(times[$0]) })
    }
}

public struct PollenDay: Equatable, Sendable {
    public let date: Date
    public let mean: Double
    public let level: PollenLevel
}

public struct PollenOutlook: Equatable, Identifiable, Sendable {
    public let pollen: Pollen
    /// Nil when the source has too few hours for today.
    public let today: PollenDay?
    /// Today and the next days; empty where the source has no pollen data.
    public let days: [PollenDay]
    public var id: String { pollen.id }
}

public struct Snapshot: Equatable, Sendable {
    public struct Reading: Equatable, Sendable {
        public let pollutant: Pollutant
        public let value: Double
        public let index: Double
    }

    public enum Trend: Equatable, Sendable {
        case worse(index: Double, at: Date)
        case better(index: Double, at: Date)
        case steady
    }

    public let index: Double
    public let level: AirLevel
    public let readings: [Reading]
    public let trend: Trend
    /// The highest index in the rest of the day.
    public let restOfDayPeak: Double
    public let pollen: [PollenOutlook]
    public let timeZone: TimeZone

    /// The pollutant that sets the index right now.
    public var main: Reading? { readings.first }

    /// The chosen allergy with the highest load today, when it is at least high.
    public var pollenAlarm: PollenOutlook? {
        pollen.filter { ($0.today?.level ?? .none) >= .high }
            .max { ($0.today!.level, $0.today!.mean) < ($1.today!.level, $1.today!.mean) }
    }

    public init?(_ f: Forecast, now: Date, allergies: Set<Pollen>) {
        guard let i = f.index(at: now), let index = f.value("european_aqi", i) else { return nil }
        self.index = index
        level = AirLevel(index: index)
        timeZone = f.timeZone

        readings = Pollutant.allCases.compactMap { p in
            guard let v = f.value(p.rawValue, i), let x = f.value(p.indexName, i) else { return nil }
            return Reading(pollutant: p, value: v, index: x)
        }.sorted { $0.index > $1.index }

        let ahead = (i + 1 ..< max(i + 1, min(i + 13, f.times.count))).compactMap { j in
            f.value("european_aqi", j).map { (index: $0, at: Date(timeIntervalSince1970: Double(f.times[j]))) }
        }
        let high = ahead.max { $0.index < $1.index }, low = ahead.min { $0.index < $1.index }
        // Only report a change that matters: 10 points or another band.
        if let high, high.index - index >= 10 || (high.index > index && AirLevel(index: high.index) > level) {
            trend = .worse(index: high.index, at: high.at)
        } else if let low, index - low.index >= 10 || (low.index < index && AirLevel(index: low.index) < level) {
            trend = .better(index: low.index, at: low.at)
        } else {
            trend = .steady
        }

        let days = (0 ..< 4).map { f.day($0, from: now) }
        restOfDayPeak = days[0].hours.filter { $0 >= i }.compactMap { f.value("european_aqi", $0) }.max() ?? index

        pollen = Pollen.allCases.filter(allergies.contains).map { p in
            let outlook = days.compactMap { day -> PollenDay? in
                let values = day.hours.compactMap { f.value(p.apiName, $0) }
                // The mean of a partial day would be misleading.
                guard values.count >= 18 else { return nil }
                let mean = values.reduce(0, +) / Double(values.count)
                return PollenDay(date: day.start, mean: mean, level: p.level(dailyMean: mean))
            }
            return PollenOutlook(pollen: p, today: outlook.first { $0.date == days[0].start }, days: outlook)
        }
    }

    /// Today's alert, or nil when there is nothing to report.
    public var alert: (title: String, body: String)? {
        if let a = pollenAlarm, let t = a.today {
            return ("\(a.pollen.name): nivel \(t.level.name) azi",
                    "Media zilei este de \(Int(t.mean.rounded())) grăunțe/m³.")
        }
        let peak = AirLevel(index: restOfDayPeak)
        guard peak >= .poor else { return nil }
        return ("Aer \(peak.name.lowercased()) azi", "Indicele ajunge până la \(Int(restOfDayPeak.rounded())).")
    }
}

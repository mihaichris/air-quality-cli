import AerCore
import AppKit
import CoreLocation
import Observation
import ServiceManagement
import UserNotifications

@MainActor @Observable
final class Store: NSObject {
    private(set) var snapshot: Snapshot?
    private(set) var fetchedAt: Date?
    private(set) var isLoading = false
    /// The user asked for their location and macOS has not answered yet.
    private(set) var isLocating = false
    private(set) var problem: String?
    private(set) var results: [Place] = []
    private(set) var searchedNothing = false

    private(set) var place: Place? { didSet { save(place, "place") } }
    private(set) var followsLocation: Bool { didSet { defaults.set(followsLocation, forKey: "followsLocation") } }
    var allergies: Set<Pollen> { didSet { save(allergies, "allergies"); update() } }
    private(set) var alerts: Bool { didSet { defaults.set(alerts, forKey: "alerts") } }
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored private var forecast: Forecast?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let location = CLLocationManager()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTry: Date?
    @ObservationIgnored private var requestID = 0

    /// The European model updates once a day, so four requests a day are enough.
    private let maxAge: TimeInterval = 6 * 3600
    private let retryAfter: TimeInterval = 10 * 60
    private let searchFailed = "Căutarea nu a mers. Verifică internetul."

    private var isFresh: Bool {
        snapshot != nil && fetchedAt.map { clock().timeIntervalSince($0) < maxAge } == true
    }

    init(defaults: UserDefaults = .standard, clock: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.clock = clock
        place = Self.load("place", defaults)
        followsLocation = defaults.bool(forKey: "followsLocation")
        allergies = Self.load("allergies", defaults) ?? []
        alerts = defaults.bool(forKey: "alerts")
        forecast = Self.load("forecast", defaults)
        fetchedAt = defaults.object(forKey: "fetchedAt") as? Date
        super.init()
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        update()
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer?.tolerance = 60
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                // The network needs a few seconds after wake.
                try? await Task.sleep(for: .seconds(8))
                self?.woke()
            }
        }
        tick()
    }

    private func woke() {
        lastTry = nil
        // The Mac may have woken up in another city.
        if followsLocation { location.requestLocation() }
        tick()
    }

    func tick() {
        update()
        alertIfNeeded()
        let triedJustNow = lastTry.map { clock().timeIntervalSince($0) < retryAfter } == true
        if !isFresh, !triedJustNow { refresh() }
    }

    func refresh() {
        lastTry = clock()
        if followsLocation { location.requestLocation() }
        Task { await fetch() }
    }

    private func fetch() async {
        guard let place else { return }
        requestID += 1
        let id = requestID
        isLoading = true
        defer { if id == requestID { isLoading = false } }
        do {
            let new = try await OpenMeteo.forecast(for: place)
            guard id == requestID else { return }
            apply(new)
            alertIfNeeded()
        } catch {
            guard id == requestID else { return }
            problem = "Nu am putut lua datele. Încerc din nou în câteva minute."
        }
    }

    func apply(_ new: Forecast) {
        forecast = new
        fetchedAt = clock()
        save(new, "forecast")
        defaults.set(fetchedAt, forKey: "fetchedAt")
        problem = nil
        update()
        if snapshot == nil { problem = "Sursa nu are date despre aer pentru locul acesta." }
    }

    private func update() {
        snapshot = forecast.flatMap { Snapshot($0, now: clock(), allergies: allergies) }
    }

    // MARK: Place

    func choose(_ new: Place, following: Bool = false) {
        // A background location check must not hide a forecast error.
        if !following || isLocating { problem = nil }
        followsLocation = following
        isLocating = false
        results = []
        searchedNothing = false
        // A followed location is rounded to 0.1°, so a few metres can change it by one step.
        let tolerance = following ? 0.15 : 0.05
        let moved = place.map { abs($0.latitude - new.latitude) + abs($0.longitude - new.longitude) > tolerance } ?? true
        guard moved || snapshot == nil else {
            // Keep the coordinates of the forecast, so that small steps cannot add up unnoticed.
            place = place.map { Place(name: new.name, region: new.region, latitude: $0.latitude, longitude: $0.longitude) }
            return
        }
        place = new
        // The saved forecast and any reply still on its way belong to the previous place.
        requestID += 1
        forecast = nil
        fetchedAt = nil
        defaults.removeObject(forKey: "forecast")
        defaults.removeObject(forKey: "fetchedAt")
        update()
        lastTry = clock()
        Task { await fetch() }
    }

    func useLocation() {
        problem = nil
        isLocating = true
        switch location.authorizationStatus {
        case .notDetermined: location.requestWhenInUseAuthorization()
        case .denied, .restricted: locationRefused()
        default: location.requestLocation()
        }
    }

    private func locationRefused() {
        followsLocation = false
        isLocating = false
        problem = "macOS nu îmi dă locația. Caută orașul sau permite accesul din Configurări sistem."
    }

    func search(_ text: String) async {
        let text = text.trimmingCharacters(in: .whitespaces)
        searchedNothing = false
        guard text.count >= 2 else { results = []; return }
        do {
            let found = try await OpenMeteo.search(text)
            guard !Task.isCancelled else { return }
            results = found
            searchedNothing = found.isEmpty
            if problem == searchFailed { problem = nil }
        } catch {
            guard !Task.isCancelled else { return }
            problem = searchFailed
        }
    }

    // MARK: Alerts and login

    func setAlerts(_ on: Bool) async {
        guard on else { alerts = false; return }
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        alerts = granted
        if !granted { problem = "macOS nu permite alertele. Le poți activa din Configurări sistem, Notificări." }
        alertIfNeeded()
    }

    /// At most one alert a day, the first time the Mac is awake after 7:00 with a fresh forecast.
    private func alertIfNeeded() {
        guard alerts, isFresh, let place, let snapshot, let alert = snapshot.alert else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = snapshot.timeZone
        let now = clock()
        guard calendar.component(.hour, from: now) >= 7 else { return }
        if let last = defaults.object(forKey: "lastAlert") as? Date, calendar.isDate(last, inSameDayAs: now) { return }
        defaults.set(now, forKey: "lastAlert")
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = "\(place.name): \(alert.body)"
        content.sound = .default
        UNUserNotificationCenter.current().add(.init(identifier: "today", content: content, trigger: nil))
    }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = "Nu am putut schimba pornirea automată."
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: Storage

    private func save(_ value: some Encodable, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<T: Decodable>(_ key: String, _ defaults: UserDefaults) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}

extension Store: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard followsLocation || isLocating else { return }
            switch location.authorizationStatus {
            case .notDetermined: break
            case .denied, .restricted: locationRefused()
            default: location.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let here = locations.last else { return }
        Task { @MainActor in
            guard followsLocation || isLocating else { return }
            let mark = try? await CLGeocoder().reverseGeocodeLocation(here, preferredLocale: Locale(identifier: "ro_RO")).first
            guard followsLocation || isLocating else { return }
            choose(Place(name: mark?.locality ?? "Locația mea", region: mark?.country,
                         latitude: here.coordinate.latitude, longitude: here.coordinate.longitude).rounded, following: true)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            // A background check can fail quietly, because the last place is still good.
            guard isLocating else { return }
            isLocating = false
            problem = "Nu am găsit locația. Încearcă din nou sau caută orașul."
        }
    }
}

import AerCore
import AppKit
import SwiftUI

/// Draws the panel to a PNG from a saved forecast, without touching the app's settings:
/// Aer --render out.png --data forecast.json --now <unix seconds> --allergies ragweed,grass [--settings] [--dark] [--welcome]
@MainActor
func renderPreview(_ args: [String]) {
    func value(_ name: String) -> String? {
        args.firstIndex(of: name).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
    }
    _ = NSApplication.shared
    let suite = "aer-preview-\(ProcessInfo.processInfo.processIdentifier)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let now = value("--now").flatMap(Double.init).map(Date.init(timeIntervalSince1970:)) ?? Date()
    if !args.contains("--welcome") {
        defaults.set(try? JSONEncoder().encode(Place(name: "București", latitude: 44.4, longitude: 26.1)), forKey: "place")
        defaults.set(value("--data").flatMap { FileManager.default.contents(atPath: $0) }, forKey: "forecast")
        defaults.set(now, forKey: "fetchedAt")
        let chosen = Set((value("--allergies") ?? "").split(separator: ",").compactMap { Pollen(rawValue: String($0)) })
        defaults.set(try? JSONEncoder().encode(chosen), forKey: "allergies")
    }
    let store = Store(defaults: defaults, clock: { now })
    let content = VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 5) { Image(nsImage: BarLook(store.snapshot).image); Text(BarLook(store.snapshot).title) }.padding(.horizontal, 16).padding(.top, 10)
        Divider()
        Panel(store: store, showsSettings: args.contains("--settings"))
    }
    .background(Color(nsColor: .windowBackgroundColor))
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: .init(origin: .zero, size: host.fittingSize), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: args.contains("--dark") ? .darkAqua : .aqua)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.4))
    guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { exit(1) }
    host.cacheDisplay(in: host.bounds, to: rep)
    guard let out = value("--render"), let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
    do { try png.write(to: URL(fileURLWithPath: out)) } catch { print(error); exit(1) }
}

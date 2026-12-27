import AerCore
import AppKit
import Observation
import SwiftUI

/// The menu bar item and its panel.
@MainActor
final class BarItem: NSObject, NSApplicationDelegate {
    private let store = Store()
    private var item: NSStatusItem!
    private let popover = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.imagePosition = .imageLeading
        popover.behavior = .transient
        let host = NSHostingController(rootView: Panel(store: store))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        store.start()
        draw()
    }

    @objc private func toggle() {
        guard let button = item.button else { return }
        if popover.isShown { return popover.performClose(nil) }
        store.tick()
        // Without activation the search field gets no keyboard input.
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// Redraws the item whenever the data changes.
    private func draw() {
        let look = withObservationTracking { BarLook(store.snapshot) } onChange: { [weak self] in
            Task { @MainActor in self?.draw() }
        }
        item.button?.image = look.image
        item.button?.title = look.title
        item.button?.setAccessibilityLabel(look.spoken)
        item.button?.toolTip = look.spoken
    }
}

struct BarLook {
    let image: NSImage
    let title: String
    let spoken: String

    init(_ snapshot: Snapshot?) {
        if let s = snapshot, let alarm = s.pollenAlarm, let today = alarm.today {
            image = dotImage(today.level.color)
            title = alarm.pollen.name
            spoken = "\(alarm.pollen.name): nivel \(today.level.name)"
        } else if let s = snapshot {
            image = dotImage(s.level.color)
            title = "\(Int(s.index.rounded()))"
            spoken = "Calitatea aerului: \(title), \(s.level.name.lowercased())"
        } else {
            image = NSImage(systemSymbolName: "leaf", accessibilityDescription: nil) ?? NSImage()
            title = ""
            spoken = "Calitatea aerului"
        }
    }
}

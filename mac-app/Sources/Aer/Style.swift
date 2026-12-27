import AerCore
import AppKit
import SwiftUI

extension AirLevel {
    var color: NSColor {
        switch self {
        case .good: .systemGreen
        case .fair: .systemTeal
        case .moderate: .systemYellow
        case .poor: .systemOrange
        case .veryPoor: .systemRed
        case .extremelyPoor: .systemPurple
        }
    }
}

extension PollenLevel {
    var color: NSColor {
        switch self {
        case .none: .tertiaryLabelColor
        case .low: .systemGreen
        case .moderate: .systemYellow
        case .high: .systemOrange
        case .veryHigh: .systemRed
        }
    }
}

/// Template images are drawn in one colour in the menu bar, so this one is not a template.
func dotImage(_ color: NSColor) -> NSImage {
    let image = NSImage(size: NSSize(width: 10, height: 10), flipped: false) { rect in
        color.setFill()
        NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5)).fill()
        return true
    }
    image.isTemplate = false
    return image
}

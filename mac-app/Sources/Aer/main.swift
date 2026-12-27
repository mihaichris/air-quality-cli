import AppKit

MainActor.assumeIsolated {
    let args = CommandLine.arguments
    if args.contains("--render") { return renderPreview(args) }
    let bar = BarItem()
    NSApplication.shared.delegate = bar
    NSApplication.shared.run()
}

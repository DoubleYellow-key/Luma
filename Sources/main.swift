import AppKit
let app = NSApplication.shared
let delegate = Delegate()
app.setActivationPolicy(CommandLine.arguments.contains("--cove-preview") ? .accessory : .regular)
app.delegate = delegate
app.run()

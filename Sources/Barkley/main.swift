import AppKit

let arguments = CommandLine.arguments
if arguments.count == 3, arguments[1] == "--export-iconset" {
    do {
        try AppIcon.exportIconset(to: URL(fileURLWithPath: arguments[2]))
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("Couldn't write the iconset: \(error)\n".utf8))
        exit(1)
    }
}

// Quit properly when stopped from the command line or by logging out, so Barkley hands the
// Touch Bar back. Otherwise macOS tidies up after him a little later, and that can take the
// bar of a newly started Barkley with it.
signal(SIGTERM, SIG_IGN)
let stopSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
stopSignal.setEventHandler { NSApp.terminate(nil) }
stopSignal.resume()

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

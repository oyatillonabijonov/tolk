import Cocoa
import Carbon
import InputMethodKit

func fail(_ message: String) -> Never {
    fputs("Tolk: \(message)\n", stderr)
    exit(EXIT_FAILURE)
}

let bundle = Bundle.main
if CommandLine.arguments.dropFirst().first == "--shortcut-agent" {
    guard let sourceID = bundle.object(forInfoDictionaryKey: "TISInputSourceID") as? String else {
        fail("missing input source identifier")
    }
    let agent = ShortcutAgent(sourceID: sourceID)
    withExtendedLifetime(agent) { agent.run() }
    exit(EXIT_SUCCESS)
}

if CommandLine.arguments.dropFirst().first == "--register-input-source" {
    guard let sourceID = bundle.object(forInfoDictionaryKey: "TISInputSourceID") as? String else {
        fail("missing input source identifier")
    }
    let filter = [kTISPropertyInputSourceID as String: sourceID] as CFDictionary
    func isRegistered() -> Bool {
        guard let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() else { return false }
        return CFArrayGetCount(sources) > 0
    }
    if !isRegistered() {
        let status = TISRegisterInputSource(bundle.bundleURL as CFURL)
        guard status == noErr else { fail("input source registration failed (\(status))") }
    }
    guard isRegistered() else {
        fail("the input source is not yet visible in this login session")
    }
    exit(EXIT_SUCCESS)
}

guard let identifier = bundle.bundleIdentifier,
      let connectionName = bundle.object(forInfoDictionaryKey: "InputMethodConnectionName") as? String,
      let controllerName = bundle.object(forInfoDictionaryKey: "InputMethodServerControllerClass") as? String,
      controllerName == NSStringFromClass(LatRuInputController.self) else {
    fail("missing input method bundle metadata. Launch the assembled Tolk.app.")
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
guard let server = IMKServer(name: connectionName, bundleIdentifier: identifier) else {
    fail("could not start the input method server")
}
withExtendedLifetime(server) {
    app.run()
}

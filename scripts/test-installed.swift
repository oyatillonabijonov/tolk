import AppKit
import Carbon

final class TestTextView: NSTextView {
    var ignoresReplacementRange = false

    override func setMarkedText(_ text: Any, selectedRange selection: NSRange, replacementRange range: NSRange) {
        let target = ignoresReplacementRange ? NSRange(location: NSNotFound, length: 0) : range
        super.setMarkedText(text, selectedRange: selection, replacementRange: target)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let previousApp = NSWorkspace.shared.frontmostApplication
let original = TISCopyCurrentKeyboardInputSource()!.takeRetainedValue()
let frame = NSRect(x: 0, y: 0, width: 530, height: 120)
let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
window.title = "Tolk keyboard integration test"
let field = TestTextView(frame: frame)
field.isAutomaticSpellingCorrectionEnabled = false
field.isAutomaticQuoteSubstitutionEnabled = false
window.contentView = field
window.center()

func pause(_ milliseconds: UInt64) async {
    try? await Task.sleep(nanoseconds: milliseconds * 1_000_000)
}

// Physical keycodes reach the installed IME through this test field’s input context.
@MainActor func press(_ code: Int, shift: Bool = false) async {
    let cg = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: CGKeyCode(code), keyDown: true)!
    cg.flags = shift ? .maskShift : []
    let event = NSEvent(cgEvent: cg)!
    if field.inputContext?.handleEvent(event) != true { window.sendEvent(event) }
    await pause(20)
}

let keys: [Character: Int] = [
    "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
    "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
    "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
    "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
    "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
    "z": kVK_ANSI_Z, "'": kVK_ANSI_Quote, " ": kVK_Space
]
func type(_ latin: String) async {
    for character in latin {
        await press(keys[Character(character.lowercased())]!, shift: character.isUppercase)
    }
}

Task { @MainActor in
    let requested = "org.latru.inputmethod.LatRu"
    let query = [kTISPropertyInputSourceID as String: requested] as CFDictionary
    guard let list = TISCreateInputSourceList(query, false)?.takeRetainedValue(), CFArrayGetCount(list) > 0 else {
        print("Enable Tolk before running the test.")
        exit(1)
    }
    let target = Unmanaged<TISInputSource>.fromOpaque(CFArrayGetValueAtIndex(list, 0)!).takeUnretainedValue()
    app.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(field)
    await pause(600)
    let selected = TISSelectInputSource(target)
    field.inputContext?.activate()
    field.inputContext?.selectedKeyboardInputSource = requested
    await pause(400)
    print("Selected:", selected, field.inputContext?.selectedKeyboardInputSource ?? "none", "key window:", window.isKeyWindow, "active app:", app.isActive)
    var failures = 0
    @MainActor func expect(_ description: String, _ expected: String, marked: Bool = false) {
        if field.string == expected, field.hasMarkedText() == marked {
            print("PASS", description)
        } else {
            failures += 1
            print("FAIL", description, field.string.debugDescription, field.markedRange())
        }
    }
    await type("j")
    expect("j is marked ж", "ж", marked: true)
    await type("enshini")
    await press(kVK_Space)
    expect("jenshini", "женщины ")
    await type("jensky")
    await press(kVK_ANSI_Period)
    expect("jensky with punctuation", "женщины женский.")
    await type("sh")
    await press(kVK_Delete)
    await press(kVK_RightArrow)
    await type("h")
    await press(kVK_RightArrow)
    expect("exact adjacent letters after Backspace", "женщины женский.сх")
    await type("Hello")
    await press(kVK_Escape)
    expect("Escape retains Latin", "женщины женский.схHello")
    field.string = ""
    await type("ona prishol ")
    expect("Agreement in a native text field", "она пришла ")
    field.string = ""
    await type("krasiviy devushka ")
    expect("Correct the adjacent adjective", "красивая девушка ")
    field.string = "🙂 | конец"
    field.setSelectedRange(NSRange(location: ("🙂 " as NSString).length, length: 0))
    await type("krasiviy devushka ")
    expect("Preserve text before and after the correction", "🙂 красивая девушка | конец")
    field.string = ""
    field.ignoresReplacementRange = true
    await type("krasiviy devushka ")
    expect("Preserve the adjective when the client ignores replacement ranges", "красивый девушка ")
    field.ignoresReplacementRange = false

    let tokens = "a b v g d e yo j z i y k l m n o p r s t u f x ts ch sh shch '' y' ' e' yu ya".split(separator: " ")
    let alphabet = "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
    for uppercase in [false, true] {
        field.string = ""
        for token in tokens {
            await type(uppercase ? token.uppercased() : String(token))
            await press(kVK_RightArrow, shift: uppercase)
        }
        expect("Complete " + (uppercase ? "uppercase" : "lowercase") + " alphabet", uppercase ? alphabet.uppercased() : alphabet)
    }
    if TISSelectInputSource(original) != noErr {
        print("Could not restore the original input source")
        failures += 1
    }
    window.orderOut(nil)
    previousApp?.activate(options: [])
    exit(failures == 0 ? 0 : 1)
}
app.run()

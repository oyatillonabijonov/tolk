import Cocoa
import Carbon
import InputMethodKit
import LatRuCore

@objc(LatRuInputController)
final class LatRuInputController: IMKInputController {
    private static let spellingQueue = DispatchQueue(label: "local.latru.spelling", qos: .userInitiated)
    private static let spellingEngine = TransliterationEngine()
    private static let implicitRange = NSRange(location: NSNotFound, length: 0)
    private static let shortcutModifiers: NSEvent.ModifierFlags = [.command, .control, .option]

    private var composition = CompositionBuffer()
    private var pendingLookup: DispatchWorkItem?
    private var revision = 0
    private var correctedPreview: (latin: String, word: String)?
    private var writingContext: RussianWritingContext?
    private var modifierPrefix = ""
    private var pendingModifierStart: Int?

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        (sender as? IMKTextInput)?.overrideKeyboard(withKeyboardNamed: "com.apple.keylayout.US")
    }

    override func deactivateServer(_ sender: Any!) {
        commitComposition(sender)
        super.deactivateServer(sender)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, event.type == .keyDown, let client = sender as? IMKTextInput else { return false }

        let key: CompositionBuffer.Key
        if !event.modifierFlags.intersection(Self.shortcutModifiers).isEmpty {
            key = .forward
        } else {
            switch Int(event.keyCode) {
            case kVK_Delete: key = .backspace
            case kVK_Escape: key = .escape
            case kVK_RightArrow: key = .acceptPhonetic(uppercase: event.modifierFlags.contains(.shift))
            case kVK_Return, kVK_ANSI_KeypadEnter: key = .forward
            default: key = .text(event.characters ?? "")
            }
        }
        verifyModifierRange(in: client)
        var replacement = Self.implicitRange
        let startingWord = composition.latin.isEmpty
        let effect = composition.handle(key, resolve: resolve)
        if startingWord, case .mark(let preview) = effect, !preview.isEmpty {
            writingContext = readContext(from: client)
            if let context = writingContext, context.hasAgreeingModifier {
                // Reopen a preceding modifier before the new inline session starts.
                // A client that ignores the range keeps its committed text untouched.
                let length = context.suffix.utf16.count
                let start = client.selectedRange().location
                if start != NSNotFound, start >= length {
                    replacement = NSRange(location: start - length, length: length)
                    modifierPrefix = context.suffix
                    pendingModifierStart = replacement.location
                }
            }
        }
        return apply(effect, to: client, replacement: replacement)
    }

    override func commitComposition(_ sender: Any!) {
        if let client = sender as? IMKTextInput ?? self.client() {
            verifyModifierRange(in: client)
            _ = apply(composition.handle(.forward, resolve: resolve), to: client)
        }
    }

    // Some clients insert our new mark at the caret and leave the original
    // modifier in place. Inspect the document, since IMK can cache the old mark.
    @discardableResult
    private func verifyModifierRange(in client: IMKTextInput) -> Bool {
        guard let start = pendingModifierStart else { return false }
        let length = modifierPrefix.utf16.count
        let duplicate = NSRange(location: start + length, length: length)
        let selection = client.selectedRange()
        guard selection.location != NSNotFound, NSMaxRange(selection) >= NSMaxRange(duplicate),
              client.attributedSubstring(from: duplicate)?.string == modifierPrefix else { return false }
        pendingModifierStart = nil
        modifierPrefix = ""
        return true
    }

    private func apply(_ effect: CompositionBuffer.Effect, to client: IMKTextInput,
                       replacement: NSRange = implicitRange) -> Bool {
        switch effect {
        case .passThrough:
            return false
        case .mark(let preview):
            cancelLookup()
            if preview.isEmpty {
                pendingModifierStart = nil
                writingContext = nil
                client.insertText(modifierPrefix, replacementRange: Self.implicitRange)
                modifierPrefix = ""
            } else {
                mark(preview, in: client, replacement: replacement)
                if pendingModifierStart != nil {
                    let lookupRevision = revision
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.revision == lookupRevision, let client = self.client(),
                              self.verifyModifierRange(in: client) else { return }
                        self.mark(preview, in: client)
                    }
                }
                scheduleLookup(for: composition.latin, phoneticPreview: preview)
            }
            return true
        case .insertPhonetic(let text):
            cancelLookup()
            pendingModifierStart = nil
            writingContext = nil
            client.insertText(modifierPrefix + text, replacementRange: Self.implicitRange)
            modifierPrefix = ""
            return true
        case .commit(let text, let consumeKey):
            cancelLookup()
            pendingModifierStart = nil
            let context = writingContext
            writingContext = nil
            var prefix = modifierPrefix
            modifierPrefix = ""
            if !prefix.isEmpty, let context {
                let noun = String(text.prefix(while: \.isLetter))
                if let correction = Self.spellingQueue.sync(execute: {
                    Self.spellingEngine.previousWordCorrection(before: noun, context: context)
                }) {
                    prefix = correction + context.trailingSpace
                }
            }
            client.insertText(prefix + text, replacementRange: Self.implicitRange)
            return consumeKey
        }
    }

    private func readContext(from client: IMKTextInput) -> RussianWritingContext? {
        let selection = client.selectedRange()
        guard selection.location != NSNotFound, selection.location > 0, selection.length == 0 else { return nil }

        let count = min(96, selection.location)
        let range = NSRange(location: selection.location - count, length: count)
        guard let text = client.attributedSubstring(from: range), text.length == count else { return nil }
        let prefix = range.location == 0 ? text.string : String(text.string.drop(while: { !$0.isWhitespace }))
        return RussianWritingContext(textBeforeWord: prefix)
    }

    private func mark(_ text: String, in client: IMKTextInput, replacement: NSRange = implicitRange) {
        let underlined = NSMutableAttributedString(string: modifierPrefix)
        underlined.append(NSAttributedString(string: text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue]))
        client.setMarkedText(
            underlined, selectionRange: NSRange(location: underlined.length, length: 0),
            replacementRange: replacement
        )
    }

    private func scheduleLookup(for latin: String, phoneticPreview: String) {
        guard (3...48).contains(latin.count) else { return }
        let lookupRevision = revision
        let context = writingContext
        let lookup = DispatchWorkItem { [weak self] in
            let corrected = Self.spellingEngine.convert(latin, context: context)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.revision == lookupRevision, let client = self.client() else { return }
                self.correctedPreview = (latin, corrected)
                if corrected != phoneticPreview {
                    self.mark(corrected, in: client)
                }
            }
        }
        pendingLookup = lookup
        Self.spellingQueue.asyncAfter(deadline: .now() + .milliseconds(25), execute: lookup)
    }

    private func cancelLookup() {
        pendingLookup?.cancel()
        pendingLookup = nil
        correctedPreview = nil
        revision &+= 1
    }

    private func resolve(_ latin: String) -> String {
        if let preview = correctedPreview, preview.latin == latin { return preview.word }
        guard (3...48).contains(latin.count) else { return TransliterationEngine.phoneticPreview(for: latin) }
        pendingLookup?.cancel()
        let context = writingContext
        // A delimiter can arrive before the pending preview has been corrected.
        return Self.spellingQueue.sync { Self.spellingEngine.convert(latin, context: context) }
    }
}

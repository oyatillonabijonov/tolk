import UIKit

protocol TypingTarget: UIKeyInput {
    func updateMarkedText(_ text: String, range: NSRange)
    func unmarkText()
}

extension UITextView: TypingTarget {
    func updateMarkedText(_ text: String, range: NSRange) {
        setMarkedText(text, selectedRange: range)
    }
}

final class TypingSession {
    private let rules = Phonetics.bundled
    private var latin = ""
    private var russian = true

    func handle(_ key: KeyboardSurface.Key, in target: TypingTarget) {
        switch key {
        case .text(let text) where russian && Self.isLatin(text):
            latin += text
            showComposition(in: target)
        case .text(let text):
            finish(in: target)
            target.insertText(text)
        case .space:
            finish(in: target)
            target.insertText(" ")
        case .enter:
            finish(in: target)
            target.insertText("\n")
        case .delete:
            if latin.popLast() == nil {
                target.deleteBackward()
            } else {
                showComposition(in: target)
            }
        case .mode:
            finish(in: target)
            russian.toggle()
        default: break
        }
    }

    func finish(in target: TypingTarget) {
        guard !latin.isEmpty else { return }
        let corrected = rules.convert(latin, commit: true)
        latin = ""
        target.updateMarkedText(corrected, range: NSRange(location: corrected.utf16.count, length: 0))
        target.unmarkText()
    }

    func reset() {
        latin = ""
    }

    private func showComposition(in target: TypingTarget) {
        let output = rules.convert(latin)
        target.updateMarkedText(output, range: NSRange(location: output.utf16.count, length: 0))
        if output.isEmpty { target.unmarkText() }
    }

    private static func isLatin(_ text: String) -> Bool {
        text.allSatisfy { $0 == "'" || ($0.isASCII && $0.isLetter) }
    }
}

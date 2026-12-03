import UIKit

final class KeyboardViewController: UIInputViewController {
    private let surface = KeyboardSurface()
    private let session = TypingSession()
    private var handlingKey = false

    override func loadView() {
        inputView = surface
        surface.globeTarget = self
        surface.globeAction = #selector(handleInputModeList(from:with:))
        surface.onKey = { [weak self] key in
            guard let self else { return }
            self.handlingKey = true
            defer { self.handlingKey = false }
            self.session.handle(key, in: ProxyTarget(self.textDocumentProxy))
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        surface.showGlobe(needsInputModeSwitchKey)
    }

    override func viewWillDisappear(_ animated: Bool) {
        session.finish(in: ProxyTarget(textDocumentProxy))
        surface.stopRepeating()
        super.viewWillDisappear(animated)
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        // A cursor move invalidates the buffer owned by the previous insertion point.
        if !handlingKey { session.reset() }
    }
}

private final class ProxyTarget: UIResponder, TypingTarget {
    private let proxy: UITextDocumentProxy
    init(_ proxy: UITextDocumentProxy) { self.proxy = proxy }
    var hasText: Bool { proxy.hasText }
    func insertText(_ text: String) { proxy.insertText(text) }
    func deleteBackward() { proxy.deleteBackward() }
    func updateMarkedText(_ text: String, range: NSRange) {
        proxy.setMarkedText(text, selectedRange: range)
    }
    func unmarkText() { proxy.unmarkText() }
}

import UIKit

final class KeyboardSurface: UIInputView, UIInputViewAudioFeedback {
    enum Key {
        case text(String), shift, delete, space, enter, mode, symbols
    }

    var onKey: ((Key) -> Void)?
    weak var globeTarget: AnyObject?
    var globeAction: Selector?
    var enableInputClicksWhenVisible: Bool { true }

    private let feedback = UIImpactFeedbackGenerator(style: .soft)
    private var haptics = UserDefaults.standard.object(forKey: "tolk-haptics") as? Bool ?? true
    private var russian = true
    private var symbols = false
    private var shift = 0
    private var lastShift = -Double.infinity
    private var repeatTimer: Timer?
    private let stack = UIStackView()
    private var rows = [UIStackView]()
    private var hasGlobe = false

    init() {
        super.init(frame: .zero, inputViewStyle: .keyboard)
        allowsSelfSizing = true
        backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.075, green: 0.075, blue: 0.10, alpha: 1)
                : UIColor(red: 0.935, green: 0.93, blue: 0.96, alpha: 1)
        }
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
        rebuild()
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 240)
    }

    func showGlobe(_ show: Bool) {
        guard show != hasGlobe else { return }
        hasGlobe = show
        rebuild()
    }

    func stopRepeating() {
        repeatTimer?.invalidate()
        repeatTimer = nil
    }

    private var accent: UIColor {
        UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.20, blue: 0.38, alpha: 1)
            : UIColor(red: 0.87, green: 0.83, blue: 0.99, alpha: 1) }
    }

    private func rebuild() {
        for row in rows {
            stack.removeArrangedSubview(row)
            row.removeFromSuperview()
        }
        rows.removeAll()
        let header = addRow(height: 34)
        header.distribution = .fill
        let label = UILabel()
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        label.text = russian ? "   Lotin → Кирилл" : "   Lotin"
        header.addArrangedSubview(label)
        let haptic = KeyButton(primary: nil, hint: nil, symbol: haptics ? "waveform" : "waveform.slash",
                               accessory: true, fill: accent)
        haptic.accessibilityLabel = "Haptika"
        haptic.accessibilityValue = haptics ? "Yoqilgan" : "O‘chirilgan"
        haptic.widthAnchor.constraint(equalToConstant: 48).isActive = true
        haptic.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.haptics.toggle()
            UserDefaults.standard.set(self.haptics, forKey: "tolk-haptics")
            if self.haptics { self.feedback.impactOccurred() }
            self.rebuild()
        }, for: .touchUpInside)
        header.addArrangedSubview(haptic)

        let strings = symbols ? ["1234567890", "@#%&-+()/", "!?.,:;\"'"] : ["qwertyuiop", "asdfghjkl", "zxcvbnm'"]
        for (index, string) in strings.enumerated() {
            let row = addRow()
            if !symbols && index == 2 {
                let icon = shift == 2 ? "capslock.fill" : shift == 1 ? "shift.fill" : "shift"
                append(.shift, title: nil, icon: icon, to: row, selected: shift > 0)
            }
            for character in string {
                let value = shift > 0 && !symbols ? character.uppercased() : String(character)
                let hint = russian && !symbols ? Phonetics.bundled.convert(value) : nil
                append(.text(value), title: value, hint: hint, to: row)
            }
            if index == 2 {
                append(.delete, title: nil, icon: "delete.left", to: row)
            }
        }

        let bottom = addRow()
        bottom.distribution = .fill
        let number = append(.symbols, title: symbols ? "ABC" : "123", to: bottom)
        let mode = append(.mode, title: russian ? "РУ" : "LAT", to: bottom, selected: true)
        if hasGlobe {
            let globe = KeyButton(primary: nil, hint: nil, symbol: "globe", accessory: true, fill: nil)
            globe.accessibilityLabel = "Keyingi klaviatura"
            globe.addTarget(globeTarget, action: globeAction ?? #selector(UIInputViewController.advanceToNextInputMode),
                            for: .allTouchEvents)
            globe.widthAnchor.constraint(equalToConstant: 40).isActive = true
            bottom.addArrangedSubview(globe)
        }
        append(.space, title: russian ? "Пробел" : "Probel", to: bottom)
        let enter = append(.enter, title: nil, icon: "return", to: bottom)
        for button in [number, mode, enter] {
            button.widthAnchor.constraint(equalToConstant: 47).isActive = true
        }
    }

    private func addRow(height: CGFloat = 44) -> UIStackView {
        let row = UIStackView()
        row.distribution = .fillEqually
        row.spacing = 4
        row.heightAnchor.constraint(equalToConstant: height).isActive = true
        stack.addArrangedSubview(row)
        rows.append(row)
        return row
    }

    @discardableResult
    private func append(_ key: Key, title: String?, hint: String? = nil, icon: String? = nil,
                        to row: UIStackView, selected: Bool = false) -> KeyButton {
        let accessory: Bool
        switch key {
        case .text: accessory = false
        default: accessory = true
        }
        let button = KeyButton(primary: title, hint: hint, symbol: icon, accessory: accessory,
                               fill: selected ? accent : nil)
        row.addArrangedSubview(button)
        button.addAction(UIAction { [weak self] _ in self?.touchDown(key) }, for: .touchDown)
        button.addAction(UIAction { [weak self] _ in self?.touchUp(key) }, for: .touchUpInside)
        button.addAction(UIAction { [weak self] _ in self?.stopRepeating() },
                         for: [.touchCancel, .touchUpOutside, .touchDragExit])
        switch key {
        case .delete:
            button.accessibilityLabel = "O‘chirish"
        case .shift: button.accessibilityLabel = "Shift"
        case .enter: button.accessibilityLabel = "Enter"
        case .mode: button.accessibilityLabel = "Tilni almashtirish"
        case .space: button.accessibilityLabel = "Probel"
        case .symbols: button.accessibilityLabel = "Harf va raqamlar"
        default: break
        }
        if case .text(let value) = key { button.accessibilityIdentifier = "key.\(value)" }
        return button
    }

    private var didRepeat = false
    private func touchDown(_ key: Key) {
        UIDevice.current.playInputClick()
        if haptics { feedback.prepare(); feedback.impactOccurred() }
        guard case .delete = key else { return }
        stopRepeating()
        didRepeat = false
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.didRepeat = true
            self.onKey?(.delete)
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.075, repeats: true) { [weak self] _ in
                self?.onKey?(.delete)
            }
        }
    }

    private func touchUp(_ key: Key) {
        stopRepeating()
        switch key {
        case .delete:
            if !didRepeat { onKey?(key) }
            didRepeat = false
        case .shift:
            let now = ProcessInfo.processInfo.systemUptime
            shift = shift == 1 && now - lastShift <= 0.34 ? 2 : shift == 0 ? 1 : 0
            lastShift = now
            rebuild()
        case .symbols:
            symbols.toggle()
            rebuild()
        case .mode:
            russian.toggle()
            shift = 0
            symbols = false
            onKey?(key)
            rebuild()
        case .text:
            onKey?(key)
            if shift == 1 && !symbols {
                shift = 0
                rebuild()
            }
        default:
            onKey?(key)
        }
    }
}

private final class KeyButton: UIControl {
    private let fill: UIColor
    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? .tertiaryLabel : fill }
    }

    init(primary: String?, hint: String?, symbol: String?, accessory: Bool, fill: UIColor?) {
        self.fill = fill ?? (accessory ? .tertiarySystemFill : .secondarySystemGroupedBackground)
        super.init(frame: .zero)
        backgroundColor = self.fill
        layer.cornerRadius = 10
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = primary
        accessibilityHint = hint
        if let symbol {
            let glyph = UIImageView(image: UIImage(systemName: symbol))
            glyph.tintColor = .label
            glyph.contentMode = .scaleAspectFit
            place(glyph)
            NSLayoutConstraint.activate([glyph.centerXAnchor.constraint(equalTo: centerXAnchor),
                                         glyph.centerYAnchor.constraint(equalTo: centerYAnchor),
                                         glyph.widthAnchor.constraint(equalToConstant: 18),
                                         glyph.heightAnchor.constraint(equalToConstant: 18)])
            return
        }
        let title = UILabel()
        title.text = primary
        title.textColor = .label
        title.font = .systemFont(ofSize: primary?.count == 1 ? 19 : 13, weight: .regular)
        place(title)
        NSLayoutConstraint.activate([title.centerXAnchor.constraint(equalTo: centerXAnchor),
                                     title.centerYAnchor.constraint(equalTo: centerYAnchor, constant: hint == nil ? 0 : -5)])
        if let hint {
            let caption = UILabel()
            caption.text = hint
            caption.textColor = .secondaryLabel
            caption.font = .systemFont(ofSize: 10)
            place(caption)
            NSLayoutConstraint.activate([caption.centerXAnchor.constraint(equalTo: centerXAnchor),
                                         caption.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3)])
        }
    }

    required init?(coder: NSCoder) { nil }

    override func accessibilityActivate() -> Bool {
        sendActions(for: [.touchDown, .touchUpInside])
        return true
    }

    private func place(_ child: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        child.isUserInteractionEnabled = false
        child.isAccessibilityElement = false
        addSubview(child)
    }
}

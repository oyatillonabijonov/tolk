public struct CompositionBuffer {
    public enum Key {
        case text(String)
        case backspace
        case escape
        case acceptPhonetic(uppercase: Bool)
        case forward
    }

    public enum Effect: Equatable {
        case passThrough
        case mark(String)
        case insertPhonetic(String)
        case commit(String, consumeKey: Bool)
    }

    private static let delimiters = Set(" .,!?;:)]\"")

    public private(set) var latin = ""

    public init() {}

    public mutating func handle(_ key: Key, resolve: (String) -> String) -> Effect {
        switch key {
        case .text(let text) where !text.isEmpty &&
             text.allSatisfy(TransliterationEngine.isCompositionCharacter):
            latin += text
            return .mark(TransliterationEngine.phoneticPreview(for: latin))
        case .backspace:
            guard latin.popLast() != nil else { return .passThrough }
            return .mark(TransliterationEngine.phoneticPreview(for: latin))
        case .escape:
            return commit(consumeKey: true) { $0 }
        case .acceptPhonetic(let uppercase):
            guard !latin.isEmpty else { return .passThrough }
            let text = TransliterationEngine.phoneticPreview(for: latin)
            latin.removeAll(keepingCapacity: true)
            return .insertPhonetic(uppercase ? text.uppercased() : text)
        case .text(let text) where text.count == 1 && text.allSatisfy(Self.delimiters.contains):
            return commit(consumeKey: true) { resolve($0) + text }
        default:
            // Let the host execute Return, navigation, shortcuts, and other commands.
            return commit(consumeKey: false, transform: resolve)
        }
    }

    private mutating func commit(consumeKey: Bool, transform: (String) -> String) -> Effect {
        guard !latin.isEmpty else { return .passThrough }
        let word = latin
        latin.removeAll(keepingCapacity: true)
        return .commit(transform(word), consumeKey: consumeKey)
    }
}

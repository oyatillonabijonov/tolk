import AppKit

protocol RussianSpellChecking {
    // nil means the system spelling service could not evaluate the word.
    func accepts(_ word: String) -> Bool?
    func guesses(for word: String) -> [String]
}

final class RussianSpellChecker: RussianSpellChecking {
    private let language = "ru"
    private let checker = NSSpellChecker.shared
    private let documentTag = NSSpellChecker.uniqueSpellDocumentTag()

    deinit {
        checker.closeSpellDocument(withTag: documentTag)
    }

    func accepts(_ word: String) -> Bool? {
        guard checker.availableLanguages.contains(language) else { return nil }
        var wordCount = 0
        let range = checker.checkSpelling(
            of: word, startingAt: 0, language: language, wrap: false,
            inSpellDocumentWithTag: documentTag, wordCount: &wordCount
        )
        guard wordCount > 0 || range.location != NSNotFound else { return nil }
        return range.location == NSNotFound
    }

    func guesses(for word: String) -> [String] {
        checker.guesses(
            forWordRange: NSRange(word.startIndex..., in: word), in: word,
            language: language, inSpellDocumentWithTag: documentTag
        ) ?? []
    }
}

import Foundation

public final class TransliterationEngine {
    private static let digraphs: [String: Character] = [
        "shch": "щ", "sch": "щ", "sh": "ш", "ch": "ч", "zh": "ж",
        "ya": "я", "yo": "ё", "yu": "ю", "ts": "ц", "tc": "ц", "kh": "х",
        "ye": "е", "e'": "э", "y'": "ы", "''": "ъ"
    ]

    private static let letters: [Character: Character] = [
        "a": "а", "b": "б", "v": "в", "g": "г", "d": "д", "e": "е", "z": "з",
        "i": "и", "y": "й", "k": "к", "l": "л", "m": "м", "n": "н", "o": "о",
        "p": "п", "r": "р", "s": "с", "t": "т", "u": "у", "f": "ф", "h": "х",
        "x": "х", "c": "ц", "w": "в", "q": "к", "j": "ж", "'": "ь"
    ]

    private static let vowels = Set("аеёиоуыэюя")
    private static let consonants = Set("бвгджзклмнпрстфхцчшщ")
    private static let softSignConsonants = Set("лтнсдрвп")
    private static let iotatedVowels = Set("яюёе")
    private static let hushingConsonants = Set("жчшщ")
    private static let russianLetters = vowels.union(consonants).union("йьъ")

    private struct Segment {
        let latin: String
        let letter: Character
        let uppercase: Bool
    }

    private struct Variant {
        let word: String
        let cost: Int
    }

    private let spelling: RussianSpellChecking
    private let cache = NSCache<NSString, NSString>()
    private lazy var agreement = RussianAgreementModel()

    public convenience init() {
        self.init(spelling: RussianSpellChecker())
    }

    init(spelling: RussianSpellChecking) {
        self.spelling = spelling
        cache.countLimit = 512
    }

    public static func isCompositionCharacter(_ character: Character) -> Bool {
        character == "'" || (character.isASCII && character.isLetter)
    }

    public static func phoneticPreview(for latin: String) -> String {
        let segments = tokenize(latin)
        return applyCase(to: String(segments.map(\.letter)), from: segments)
    }

    public func convert(_ latin: String, context: RussianWritingContext? = nil) -> String {
        let word = convertWord(latin)
        if let context, let updated = agreement.updatePredicate(word, context: context),
           spelling.accepts(updated.lowercased()) == true {
            return updated
        }
        return word
    }

    public func previousWordCorrection(before noun: String, context: RussianWritingContext) -> String? {
        guard let candidate = agreement.updateModifier(
            context.previousWord, before: noun, precededBy: context.precedingWord
        ), spelling.accepts(candidate.lowercased()) == true else { return nil }
        return candidate
    }

    private func convertWord(_ latin: String) -> String {
        let segments = Self.tokenize(latin)
        let primary = String(segments.map(\.letter))
        guard (3...48).contains(latin.count), segments.count > 1, primary.allSatisfy(Self.russianLetters.contains) else {
            return Self.applyCase(to: primary, from: segments)
        }

        let key = latin.lowercased() as NSString
        let corrected: String
        if let cached = cache.object(forKey: key) {
            corrected = cached as String
        } else if let accepted = spelling.accepts(primary) {
            corrected = resolve(primary, segments: segments, primaryAccepted: accepted)
            cache.setObject(corrected as NSString, forKey: key)
        } else {
            corrected = primary
        }
        return Self.applyCase(to: corrected, from: segments)
    }

    private static func tokenize(_ input: String) -> [Segment] {
        let original = Array(input)
        let lower = original.map { $0.isASCII ? Character($0.lowercased()) : $0 }
        var segments: [Segment] = []
        var index = 0
        while index < lower.count {
            var token = String(lower[index])
            var letter = letters[lower[index]] ?? original[index]
            for length in stride(from: min(4, lower.count - index), through: 2, by: -1) {
                let match = String(lower[index..<index + length])
                if let mapped = digraphs[match] {
                    token = match
                    letter = mapped
                    break
                }
            }
            let preceding = segments.last?.letter
            if token == "y", preceding.map(consonants.contains) == true {
                letter = "ы"
            }
            segments.append(Segment(latin: token, letter: letter, uppercase: original[index].isUppercase))
            index += token.count
        }
        return segments
    }

    private static func applyCase(to word: String, from segments: [Segment]) -> String {
        let letterCases = segments.filter { $0.letter != "ь" && $0.letter != "ъ" }.map(\.uppercase)
        guard letterCases.contains(true) else { return word }
        if letterCases.allSatisfy({ $0 }) { return word.uppercased() }
        if letterCases.first == true, !letterCases.dropFirst().contains(true) {
            return word.prefix(1).uppercased() + word.dropFirst()
        }

        // Inserted signs do not shift the case of the following letter.
        var letterIndex = 0
        return word.map { letter in
            guard letter != "ь" && letter != "ъ" else { return String(letter) }
            defer { letterIndex += 1 }
            return letterIndex < letterCases.count && letterCases[letterIndex]
                ? letter.uppercased() : String(letter)
        }.joined()
    }

    private func resolve(_ primary: String, segments: [Segment], primaryAccepted: Bool) -> String {
        if primaryAccepted {
            // Both spellings are valid. Plain "semya" defaults to "family".
            if primary == "семя", segments.map(\.latin).joined() == "semya",
               spelling.accepts("семья") == true {
                return "семья"
            }
            return primary
        }

        let guesses = spelling.guesses(for: primary)
        let generated = Self.variants(for: segments).filter { $0.word != primary }
            .sorted { ($0.cost, $0.word) < ($1.cost, $1.word) }.prefix(32)
        var scores = Dictionary(uniqueKeysWithValues: generated.map { ($0.word, $0.cost) })
        // Keep traditional j-vowel spellings such as "semja" available for dictionary resolution.
        let latin = segments.map(\.latin).joined()
        if latin.contains("j") {
            let alternate = latin.replacingOccurrences(of: "j(?=[aeou])", with: "y", options: .regularExpression)
            if alternate != latin {
                let word = String(Self.tokenize(alternate).map(\.letter))
                scores[word] = min(scores[word] ?? 40, 40)
            }
        }
        for guess in guesses.prefix(24) {
            let lowercase = guess.lowercased()
            guard guess.count <= segments.count + 2,
                  !lowercase.isEmpty, lowercase.allSatisfy(Self.russianLetters.contains)
            else { continue }
            let cost = Self.phoneticDistance(from: primary, to: lowercase)
            scores[guess] = min(scores[guess] ?? cost, cost)
        }
        scores.removeValue(forKey: primary)
        let maximumCost = segments.count < 5 ? 85 : 175
        let guessOrder = guesses.enumerated().reduce(into: [String: Int]()) { order, entry in
            order[entry.element] = order[entry.element] ?? entry.offset
        }
        let ranked = scores.filter { $0.value <= maximumCost }.sorted { left, right in
            let leftRank = guessOrder[left.key] ?? Int.max
            let rightRank = guessOrder[right.key] ?? Int.max
            return (left.value, leftRank, left.key) < (right.value, rightRank, right.key)
        }

        for (candidate, _) in ranked {
            if spelling.accepts(candidate) == true { return candidate.lowercased() }
        }
        return primary
    }

    private static func variants(for segments: [Segment]) -> [Variant] {
        var variants = [Variant(word: "", cost: 0)]
        for (index, segment) in segments.enumerated() {
            let previousLetter = index > 0 ? segments[index - 1].letter : nil
            var options = spellings(for: segment, after: previousLetter)
            if segment.latin == "y", index == segments.count - 1, index >= 2,
               previousLetter == "к", "сц".contains(segments[index - 2].letter) {
                options.append(Variant(word: "ий", cost: 20))
            }
            var next: [String: Int] = [:]
            for prefix in variants {
                for option in options {
                    let cost = prefix.cost + option.cost
                    guard cost <= 85 else { continue }
                    let word = prefix.word + option.word
                    next[word] = min(next[word] ?? cost, cost)
                    guard let previous = prefix.word.last, let first = option.word.first else { continue }
                    let beforeIotatedVowel = consonants.contains(previous) && iotatedVowels.contains(first)
                    if (softSignConsonants.contains(previous) || beforeIotatedVowel),
                       first != "ь", first != "ъ", cost + 25 <= 85 {
                        let withSoftSign = prefix.word + "ь" + option.word
                        next[withSoftSign] = min(next[withSoftSign] ?? cost + 25, cost + 25)
                    }
                    if beforeIotatedVowel, cost + 30 <= 85 {
                        let withHardSign = prefix.word + "ъ" + option.word
                        next[withHardSign] = min(next[withHardSign] ?? cost + 30, cost + 30)
                    }
                }
            }
            variants = next.sorted { ($0.value, $0.key) < ($1.value, $1.key) }
                .prefix(48).map { Variant(word: $0.key, cost: $0.value) }
        }
        var completed = Dictionary(uniqueKeysWithValues: variants.map { ($0.word, $0.cost) })
        for variant in variants where variant.cost + 25 <= 85 {
            if let last = variant.word.last, softSignConsonants.contains(last) {
                let word = variant.word + "ь"
                completed[word] = min(completed[word] ?? variant.cost + 25, variant.cost + 25)
            }
        }
        return completed.map { Variant(word: $0.key, cost: $0.value) }
    }

    private static let vowelGroups = ["еёэ", "ийы", "оа"]

    private static func spellings(for segment: Segment, after previousLetter: Character?) -> [Variant] {
        var options = [Variant(word: String(segment.letter), cost: 0)]
        for group in vowelGroups where group.contains(segment.letter) {
            options += group.filter { $0 != segment.letter }.map {
                Variant(word: String($0), cost: substitutionCost(segment.letter, $0))
            }
        }
        switch segment.latin {
        case "c": options.append(Variant(word: "к", cost: 35))
        case "w": options.append(Variant(word: "ш", cost: 35))
        case "sch": options.append(Variant(word: "сч", cost: 35))
        case "sh": options.append(Variant(word: "щ", cost: 20))
        case "o" where previousLetter.map(hushingConsonants.contains) == true:
            options.append(Variant(word: "ё", cost: 25))
        default: break
        }
        return options
    }

    private static func substitutionCost(_ left: Character, _ right: Character) -> Int {
        if left == right { return 0 }
        if vowelGroups.contains(where: { $0.contains(left) && $0.contains(right) }) { return 25 }
        if "кц".contains(left), "кц".contains(right) { return 35 }
        if "ьъ".contains(left), "ьъ".contains(right) { return 30 }
        return 100
    }

    private static func phoneticDistance(from source: String, to target: String) -> Int {
        let source = Array(source)
        let target = Array(target)
        func gapCost(_ letter: Character) -> Int {
            switch letter {
            case "ь": return 25
            case "ъ": return 30
            default: return 100
            }
        }

        var previous = [0]
        for letter in target { previous.append(previous[previous.count - 1] + gapCost(letter)) }
        var beforePrevious = previous
        for (i, left) in source.enumerated() {
            var current = [previous[0] + gapCost(left)]
            for (j, right) in target.enumerated() {
                var best = min(
                    previous[j + 1] + gapCost(left),
                    current[j] + gapCost(right),
                    previous[j] + substitutionCost(left, right)
                )
                if left == "щ", j > 0, target[j - 1] == "с", right == "ч" {
                    best = min(best, previous[j - 1] + 35)
                }
                if right == "щ", i > 0, source[i - 1] == "с", left == "ч" {
                    best = min(best, beforePrevious[j] + 35)
                }
                current.append(best)
            }
            beforePrevious = previous
            previous = current
        }
        return previous[previous.count - 1]
    }
}

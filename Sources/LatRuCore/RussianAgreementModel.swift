import Foundation
import NaturalLanguage

public struct RussianWritingContext {
    private static let ending = try! NSRegularExpression(
        pattern: #"(?<![\p{L}\p{N}_])(?:([а-яёА-ЯЁ]+)[ \t]+)?([а-яёА-ЯЁ]+)([ \t]+)\z"#
    )

    let precedingWord: String?
    let previousWord: String
    public let trailingSpace: String

    public var suffix: String { previousWord + trailingSpace }

    public var hasAgreeingModifier: Bool {
        RussianAgreementModel.canModifyNoun(previousWord, precededBy: precedingWord)
    }

    public init?(textBeforeWord: String) {
        let text = textBeforeWord as NSString
        guard let match = Self.ending.firstMatch(
            in: textBeforeWord, range: NSRange(location: 0, length: text.length)
        ) else { return nil }
        let earlier = match.range(at: 1)
        precedingWord = earlier.location == NSNotFound ? nil : text.substring(with: earlier)
        previousWord = text.substring(with: match.range(at: 2))
        trailingSpace = text.substring(with: match.range(at: 3))
    }
}

final class RussianAgreementModel {
    private enum Gender: Int {
        case masculine, feminine, neuter, plural
    }

    private struct Forms {
        let words: [String]

        init(_ masculine: String, _ feminine: String, _ neuter: String, _ plural: String) {
            words = [masculine, feminine, neuter, plural]
        }

        subscript(_ gender: Gender) -> String { words[gender.rawValue] }
    }

    private static let pronouns: [String: Gender] = [
        "он": .masculine, "она": .feminine, "оно": .neuter, "они": .plural,
        "мы": .plural, "вы": .plural
    ]
    private static let subjectModifiers: Set<String> = ["не", "уже", "ещё", "снова", "тоже", "сразу", "вчера"]
    private static let prepositions: Set<String> = [
        "в", "во", "на", "за", "под", "над", "у", "к", "ко", "с", "со", "из", "от",
        "до", "перед", "для", "про", "без", "при", "через", "об", "о", "по"
    ]
    private static let nounGenders: [String: Gender] = {
        let commonNouns: [(Gender, String)] = [
            (.masculine, "автобус адрес брат ветер воздух вопрос город день диван друг дом дождь замок инженер камень карандаш компьютер кот кошелёк лес лист мальчик магазин мастер месяц мост моряк музей мужчина мяч нож отец парень паспорт подарок поезд проект результат сад свет снег стол телефон торт уголь урок фильм чай человек шкаф экран язык"),
            (.feminine, "вещь вода встреча газета гора девочка девушка дверь дорога дочь еда женщина задача игра комната кошка книга лампа луна машина мама музыка ночь одежда подруга погода работа река рыба семья сестра собака стена страна сумка тетрадь трава улица чашка школа"),
            (.neuter, "время дело дерево здание зеркало животное кресло место море небо облако озеро окно письмо поле платье пространство радио решение слово солнце сообщение утро чувство"),
            (.plural, "брюки ворота гости деньги дети джинсы друзья каникулы люди ножницы очки родители сутки часы")
        ]
        return Dictionary(uniqueKeysWithValues: commonNouns.flatMap { gender, nouns in
            nouns.split(separator: " ").map { (String($0), gender) }
        })
    }()
    private static let predicates = [
        Forms("рад", "рада", "радо", "рады"),
        Forms("готов", "готова", "готово", "готовы"),
        Forms("должен", "должна", "должно", "должны"),
        Forms("согласен", "согласна", "согласно", "согласны"),
        Forms("уверен", "уверена", "уверено", "уверены"),
        Forms("занят", "занята", "занято", "заняты"),
        Forms("свободен", "свободна", "свободно", "свободны")
    ]
    private static let determiners = [
        Forms("мой", "моя", "моё", "мои"), Forms("твой", "твоя", "твоё", "твои"),
        Forms("наш", "наша", "наше", "наши"), Forms("ваш", "ваша", "ваше", "ваши"),
        Forms("свой", "своя", "своё", "свои"), Forms("этот", "эта", "это", "эти"),
        Forms("тот", "та", "то", "те"), Forms("один", "одна", "одно", "одни")
    ]
    private static let irregularPast = [
        Forms("шёл", "шла", "шло", "шли"), Forms("мог", "могла", "могло", "могли"),
        Forms("нёс", "несла", "несло", "несли"), Forms("вёз", "везла", "везло", "везли"),
        Forms("лёг", "легла", "легло", "легли"), Forms("рос", "росла", "росло", "росли"),
        Forms("умер", "умерла", "умерло", "умерли"), Forms("замёрз", "замёрзла", "замёрзло", "замёрзли")
    ]
    private static let pastEndings = Forms("л", "ла", "ло", "ли")

    private lazy var tagger = NLTagger(tagSchemes: [.lexicalClass, .lemma])

    static func canModifyNoun(_ word: String, precededBy previous: String?) -> Bool {
        guard previous.map({ prepositions.contains($0.lowercased()) }) != true else { return false }
        let current = word.lowercased()
        return ["ый", "ой", "ий", "ая", "яя", "ое", "ее", "ые", "ие"].contains(where: current.hasSuffix)
            || determiners.contains { $0.words.map(foldYo).contains(foldYo(current)) }
    }

    func updatePredicate(_ word: String, context: RussianWritingContext) -> String? {
        let previous = context.previousWord.lowercased()
        let earlier = context.precedingWord?.lowercased()
        let subject = Self.subjectModifiers.contains(previous) ? earlier ?? "" : previous
        let gender = Self.pronouns[subject] ?? {
            guard earlier.map(Self.prepositions.contains) != true else { return nil }
            return Self.nounGenders[subject]
        }()
        guard let gender else { return nil }

        let lowercase = word.lowercased()
        if let forms = Self.predicates.first(where: { $0.words.contains(lowercase) }) {
            return Self.matchCase(of: word, to: forms[gender])
        }

        let reflexive = lowercase.hasSuffix("ся") || lowercase.hasSuffix("сь")
        let verb = reflexive ? String(lowercase.dropLast(2)) : lowercase
        let folded = Self.foldYo(verb)
        let irregular = Self.irregularPast.lazy.compactMap { forms -> (Forms, String)? in
            guard let ending = forms.words.first(where: { folded.hasSuffix(Self.foldYo($0)) })
            else { return nil }
            return (forms, ending)
        }.first
        guard let ending = irregular?.1 ?? Self.pastEndings.words.first(where: verb.hasSuffix) else {
            return nil
        }

        let phrase = subject + " " + lowercase
        let wordStart = phrase.index(phrase.endIndex, offsetBy: -lowercase.count)
        guard let analysis = analyze(phrase, at: wordStart), analysis.tag == .verb else { return nil }
        let lemma = analysis.lemma
        let infinitive = lemma.hasSuffix("ся") || lemma.hasSuffix("сь") ? String(lemma.dropLast(2)) : lemma
        guard ["ть", "ти", "чь"].contains(where: infinitive.hasSuffix), infinitive != lowercase else { return nil }

        let root = verb.dropLast(ending.count)
        let endingForGender = (irregular?.0 ?? Self.pastEndings)[gender]
        let postfix = reflexive ? (gender == .masculine ? "ся" : "сь") : ""
        return Self.matchCase(of: word, to: root + endingForGender + postfix)
    }

    func updateModifier(_ modifier: String, before noun: String, precededBy precedingWord: String?) -> String? {
        guard precedingWord.map({ Self.prepositions.contains($0.lowercased()) }) != true,
              let gender = Self.nounGenders[noun.lowercased()] else { return nil }
        let current = modifier.lowercased()
        if let forms = Self.determiners.first(where: { $0.words.map(Self.foldYo).contains(Self.foldYo(current)) }) {
            return Self.matchCase(of: modifier, to: forms[gender])
        }
        guard ["ый", "ой", "ий", "ая", "яя", "ое", "ее", "ые", "ие"].contains(where: current.hasSuffix),
              let analysis = analyze(current + " " + noun.lowercased()), analysis.tag == .adjective,
              let forms = Self.adjectiveForms(for: analysis.lemma),
              forms.words.contains(current) else { return nil }
        return Self.matchCase(of: modifier, to: forms[gender])
    }

    private func analyze(_ phrase: String, at start: String.Index? = nil) -> (tag: NLTag, lemma: String)? {
        tagger.string = phrase
        defer { tagger.string = nil }
        tagger.setLanguage(.russian, range: phrase.startIndex..<phrase.endIndex)
        let index = start ?? phrase.startIndex
        guard let tag = tagger.tag(at: index, unit: .word, scheme: .lexicalClass).0,
              let lemma = tagger.tag(at: index, unit: .word, scheme: .lemma).0?.rawValue else { return nil }
        return (tag, lemma)
    }

    private static func adjectiveForms(for lemma: String) -> Forms? {
        let stem = String(lemma.dropLast(2))
        guard let final = stem.last else { return nil }
        switch lemma.suffix(2) {
        case "ый", "ой":
            return Forms(lemma, stem + "ая", stem + "ое", stem + ("гкхжшчщ".contains(final) ? "ие" : "ые"))
        case "ий" where "гкх".contains(final):
            return Forms(lemma, stem + "ая", stem + "ое", stem + "ие")
        case "ий" where "жшчщ".contains(final):
            return Forms(lemma, stem + "ая", stem + "ее", stem + "ие")
        case "ий":
            return Forms(lemma, stem + "яя", stem + "ее", stem + "ие")
        default:
            return nil
        }
    }

    private static func foldYo(_ text: String) -> String { text.replacingOccurrences(of: "ё", with: "е") }

    private static func matchCase(of original: String, to replacement: String) -> String? {
        guard foldYo(original.lowercased()) != foldYo(replacement) else { return nil }
        if original == original.lowercased() { return replacement }
        if original == original.uppercased() { return replacement.uppercased() }
        if original.first?.isUppercase == true, original.dropFirst() == original.dropFirst().lowercased() {
            return replacement.prefix(1).uppercased() + replacement.dropFirst()
        }
        return nil
    }
}

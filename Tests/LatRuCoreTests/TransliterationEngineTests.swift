import XCTest
@testable import LatRuCore

final class TransliterationEngineTests: XCTestCase {
    func testRequiredWordsWithMacOSRussianSpellChecker() {
        let spelling = RussianSpellChecker()
        XCTAssertEqual(spelling.accepts("привет"), true,
                       "The local macOS Russian spelling service must be reachable.")
        XCTAssertEqual(spelling.accepts("калкулятор"), false)
        let engine = TransliterationEngine(spelling: spelling)
        let examples = [
            ("odna", "одна"),
            ("kalkulyator", "калькулятор"),
            ("kompyuter", "компьютер"),
            ("bolshoy", "большой"),
            ("semya", "семья"),
            ("obyavlenie", "объявление"),
            ("privet", "привет"),
            ("khorosho", "хорошо"),
            ("xorosho", "хорошо"),
            ("horosho", "хорошо"),
            ("eto", "это"),
            ("esli", "если"),
            ("schastye", "счастье"),
            ("spasibo", "спасибо"),
            ("rabotaet", "работает"),
            ("pazhalusta", "пожалуйста"),
            ("prishol", "пришёл"),
            ("bratan", "братан")
        ]
        for (latin, expected) in examples {
            XCTAssertEqual(engine.convert(latin), expected, latin)
        }
    }

    func testCasePreservationWithCorrectionsAndCachedResults() {
        let engine = TransliterationEngine(spelling: TestDictionary(words: ["привет", "калькулятор"]))
        XCTAssertEqual(engine.convert("privet"), "привет")
        XCTAssertEqual(engine.convert("Privet"), "Привет")
        XCTAssertEqual(engine.convert("PRIVET"), "ПРИВЕТ")
        XCTAssertEqual(engine.convert("Kalkulyator"), "Калькулятор")
        XCTAssertEqual(engine.convert("KALKULYATOR"), "КАЛЬКУЛЯТОР")
        XCTAssertEqual(engine.convert("kalKulyator"), "кальКулятор")
    }

    func testLongestMatchAndExplicitSigns() {
        let examples = [
            ("shch sch sh ch zh", "щ щ ш ч ж"),
            ("ya ja yo jo yu ju", "я жа ё жо ю жу"),
            ("ts tc kh ye je", "ц ц х е же"),
            ("x h c w q", "х х ц в к"),
            ("pod''ezd", "подъезд"),
            ("kon'", "конь"),
            ("by oyna", "бы ойна")
        ]
        for (latin, expected) in examples {
            XCTAssertEqual(TransliterationEngine.phoneticPreview(for: latin), expected, latin)
        }
    }

    func testUzbekJAndCommonInflectedEndings() {
        let engine = TransliterationEngine()
        for (latin, expected) in [
            ("j", "ж"), ("je", "же"), ("jena", "жена"), ("jara", "жара"),
            ("juk", "жук"), ("jurnal", "журнал"), ("yoj", "ёж"),
            ("jenshini", "женщины"), ("Jenshini", "Женщины"), ("JENSHINI", "ЖЕНЩИНЫ"),
            ("jenshina", "женщина"), ("jensky", "женский"), ("JENSKY", "ЖЕНСКИЙ"),
            ("jenskaya", "женская"), ("russky", "русский"), ("zhenskiy", "женский"),
            ("semja", "семя"), ("jabloko", "яблоко")
        ] {
            XCTAssertEqual(engine.convert(latin), expected, latin)
        }
    }

    func testEveryRussianLetterThroughKeystrokesAndCommit() {
        let keys = "a b v g d e yo j z i y k l m n o p r s t u f x ts ch sh shch '' y' ' e' yu ya".components(separatedBy: " ")
        let alphabet = Array("абвгдеёжзийклмнопрстуфхцчшщъыьэюя")
        XCTAssertEqual(keys.count, alphabet.count)
        let engine = TransliterationEngine()
        for (input, letter) in zip(keys, alphabet) {
            for uppercase in [false, true] {
                var buffer = CompositionBuffer()
                let source = uppercase ? input.uppercased() : input
                for key in source {
                    _ = buffer.handle(.text(String(key)), resolve: { engine.convert($0) })
                }
                let expected = uppercase ? letter.uppercased() : String(letter)
                XCTAssertEqual(buffer.handle(.acceptPhonetic(uppercase: uppercase), resolve: { engine.convert($0) }),
                               .insertPhonetic(expected), input)
                XCTAssertTrue(buffer.latin.isEmpty)
                XCTAssertEqual(buffer.handle(.acceptPhonetic(uppercase: uppercase), resolve: { engine.convert($0) }), .passThrough)
            }
            XCTAssertEqual(engine.convert(input), String(letter), input)
        }
    }

    func testVariantsAreConsideredAlongsideGuesses() {
        let spelling = TestDictionary(
            words: ["счастье", "часте", "подъезд", "ёлка", "большой"],
            suggestions: ["щасте": ["часте", "неверная подсказка"]]
        )
        let engine = TransliterationEngine(spelling: spelling)
        XCTAssertEqual(engine.convert("schastye"), "счастье")
        XCTAssertEqual(engine.convert("podyezd"), "подъезд")
        XCTAssertEqual(engine.convert("elka"), "ёлка")
        XCTAssertEqual(engine.convert("balshoy"), "большой")
    }

    func testNativeGuessCanFixAnOmittedGlide() {
        let spelling = TestDictionary(
            words: ["пожалуйста", "подал"],
            suggestions: ["пажалуста": ["подал", "пожалуйста"]]
        )
        let engine = TransliterationEngine(spelling: spelling)
        XCTAssertEqual(engine.convert("pazhalusta"), "пожалуйста")
    }

    func testUnknownWordFallsBackToItsPhoneticForm() {
        let engine = TransliterationEngine(spelling: TestDictionary(words: []))
        XCTAssertEqual(engine.convert("Qwz"), "Квз")
        XCTAssertEqual(engine.convert(""), "")
    }
}

private struct TestDictionary: RussianSpellChecking {
    let words: Set<String>
    var suggestions: [String: [String]] = [:]

    func accepts(_ word: String) -> Bool? { words.contains(word) }
    func guesses(for word: String) -> [String] { suggestions[word, default: []] }
}

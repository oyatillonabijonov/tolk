import XCTest
import LatRuCore

final class RussianAgreementTests: XCTestCase {
    func testPastTenseAgreesWithNearbySubject() throws {
        let engine = TransliterationEngine()
        let examples = [
            ("Она ", "prishol", "пришла"),
            ("она ", "rabotal", "работала"),
            ("он не ", "byla", "был"),
            ("оно ", "upala", "упало"),
            ("они уже ", "shla", "шли"),
            ("девушка ", "prosnulsya", "проснулась"),
            ("она ", "GOTOV", "ГОТОВА"),
            ("он ", "Mogla", "Мог")
        ]
        for (before, latin, expected) in examples {
            let context = try XCTUnwrap(RussianWritingContext(textBeforeWord: before))
            XCTAssertEqual(engine.convert(latin, context: context), expected, before + latin)
        }
    }

    func testModifierAgreesWithFollowingNoun() throws {
        let engine = TransliterationEngine()
        let examples = [
            ("красивый ", "девушка", "красивая"),
            ("Добрая  ", "брат", "Добрый"),
            ("синий ", "окно", "синее"),
            ("большой ", "дерево", "большое"),
            ("хороший ", "люди", "хорошие"),
            ("мой ", "машина", "моя")
        ]
        for (before, noun, expected) in examples {
            let context = try XCTUnwrap(RussianWritingContext(textBeforeWord: before))
            XCTAssertEqual(engine.previousWordCorrection(before: noun, context: context), expected, before + noun)
        }
    }

    func testContextStaysWithinThePhraseAndAvoidsUnknownGender() throws {
        let engine = TransliterationEngine()
        XCTAssertNil(RussianWritingContext(textBeforeWord: "она. "))
        XCTAssertNil(RussianWritingContext(textBeforeWord: "она\n"))
        XCTAssertNil(RussianWritingContext(textBeforeWord: "helloона "))
        let firstPerson = try XCTUnwrap(RussianWritingContext(textBeforeWord: "я "))
        XCTAssertEqual(engine.convert("prishyol", context: firstPerson), engine.convert("prishyol"))
        let subject = try XCTUnwrap(RussianWritingContext(textBeforeWord: "она "))
        XCTAssertEqual(engine.convert("stul", context: subject), "стул")
        let object = try XCTUnwrap(RussianWritingContext(textBeforeWord: "в дом "))
        XCTAssertEqual(engine.convert("voshla", context: object), engine.convert("voshla"))
        let adjectiveInPrepositionalPhrase = try XCTUnwrap(RussianWritingContext(textBeforeWord: "в красивый "))
        XCTAssertNil(engine.previousWordCorrection(before: "школа", context: adjectiveInPrepositionalPhrase))
    }
}

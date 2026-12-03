import XCTest
import LatRuCore

final class CompositionBufferTests: XCTestCase {
    private func corrected(_ latin: String) -> String {
        XCTAssertEqual(latin, "semya")
        return "семья"
    }

    func testPunctuationAndSpaceCommitCorrectedWordWithLiteralDelimiter() {
        for delimiter in " .,!?;:)]\"" {
            var composition = CompositionBuffer()
            XCTAssertEqual(composition.handle(.text("semya"), resolve: corrected), .mark("семя"))
            XCTAssertEqual(
                composition.handle(.text(String(delimiter)), resolve: corrected),
                .commit("семья" + String(delimiter), consumeKey: true)
            )
            XCTAssertTrue(composition.latin.isEmpty)
            XCTAssertEqual(composition.handle(.text(String(delimiter)), resolve: corrected), .passThrough)
        }
    }

    func testNativeCommandsIncludingReturnAreForwardedAfterCommit() {
        var composition = CompositionBuffer()
        XCTAssertEqual(composition.handle(.forward, resolve: corrected), .passThrough)
        _ = composition.handle(.text("semya"), resolve: corrected)
        XCTAssertEqual(composition.handle(.forward, resolve: corrected), .commit("семья", consumeKey: false))
        XCTAssertEqual(composition.handle(.forward, resolve: corrected), .passThrough)
    }

    func testBackspaceReprocessesTheLatinBufferAndClearsTheLastMark() {
        var composition = CompositionBuffer()
        XCTAssertEqual(composition.handle(.text("sh"), resolve: corrected), .mark("ш"))
        XCTAssertEqual(composition.handle(.backspace, resolve: corrected), .mark("с"))
        XCTAssertEqual(composition.handle(.backspace, resolve: corrected), .mark(""))
        XCTAssertEqual(composition.handle(.backspace, resolve: corrected), .passThrough)
    }

    func testEscapeCommitsRawLatinWithItsCaseAndApostrophes() {
        var composition = CompositionBuffer()
        _ = composition.handle(.text("O'Neil"), resolve: corrected)
        XCTAssertEqual(composition.handle(.escape, resolve: corrected), .commit("O'Neil", consumeKey: true))
        XCTAssertEqual(composition.handle(.escape, resolve: corrected), .passThrough)
    }
}

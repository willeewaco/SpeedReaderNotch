import XCTest
import SwiftUI
@testable import SpeedReaderNotch

final class TokenizerTests: XCTestCase {

    func testSplitsWordsAndFlagsPunctuation() {
        let tokens = Tokenizer.tokenize(text: "Hello, world. Next paragraph!\nSecond one.")
        XCTAssertEqual(tokens.map(\.text), ["Hello,", "world.", "Next", "paragraph!", "Second", "one."])

        XCTAssertTrue(tokens[0].endsClause)      // "Hello,"
        XCTAssertFalse(tokens[0].endsSentence)
        XCTAssertTrue(tokens[1].endsSentence)    // "world."
        XCTAssertTrue(tokens[3].endsParagraph)   // "paragraph!" ends the first paragraph
        XCTAssertTrue(tokens[5].endsParagraph)   // "one." ends the second
    }

    func testIgnoresExtraWhitespace() {
        let tokens = Tokenizer.tokenize(text: "  a   b \n\n c  ")
        XCTAssertEqual(tokens.map(\.text), ["a", "b", "c"])
    }
}

final class ORPTests: XCTestCase {

    func testShortWordsAnchorNearStart() {
        XCTAssertEqual(ORP.anchorIndex(for: "a", fraction: 0.35), 0)
        XCTAssertEqual(ORP.anchorIndex(for: "to", fraction: 0.35), 0)
    }

    func testMediumWordAnchor() {
        // "reading": 7 letters → round(6 * 0.35) = 2 → "a"
        let parts = ORP.split(word: "reading", fraction: 0.35)
        XCTAssertEqual(parts.before, "re")
        XCTAssertEqual(parts.anchor, "a")
        XCTAssertEqual(parts.after, "ding")
    }

    func testPunctuationDoesNotShiftAnchor() {
        // Quoted word should anchor on the same letter as the bare word.
        let bare = ORP.split(word: "reading", fraction: 0.35)
        let quoted = ORP.split(word: "\u{201C}reading,\u{201D}", fraction: 0.35)
        XCTAssertEqual(bare.anchor, quoted.anchor)
    }

    func testSplitReassemblesToOriginal() {
        for word in ["a", "it", "notch", "extraordinary", "\u{201C}hello!\u{201D}"] {
            let parts = ORP.split(word: word, fraction: 0.35)
            XCTAssertEqual(parts.before + parts.anchor + parts.after, word)
        }
    }
}

final class PacingTests: XCTestCase {

    private let pacing = SmartPacing(
        commaMultiplier: 1.6,
        sentenceMultiplier: 2.2,
        paragraphMultiplier: 3.0,
        longWordThreshold: 9,
        longWordMultiplier: 1.3
    )

    private func token(_ text: String, clause: Bool = false, sentence: Bool = false, paragraph: Bool = false) -> WordToken {
        WordToken(text: text, endsClause: clause, endsSentence: sentence, endsParagraph: paragraph)
    }

    func testBaseInterval() {
        let duration = pacing.duration(for: token("word"), wordsPerMinute: 300)
        XCTAssertEqual(duration, 0.2, accuracy: 0.0001)   // 60/300
    }

    func testSentencePauseBeatsCommaPause() {
        let duration = pacing.duration(for: token("end.", clause: true, sentence: true), wordsPerMinute: 300)
        XCTAssertEqual(duration, 0.2 * 2.2, accuracy: 0.0001)
    }

    func testLongWordSlowsDown() {
        let duration = pacing.duration(for: token("extraordinary"), wordsPerMinute: 300)
        XCTAssertEqual(duration, 0.2 * 1.3, accuracy: 0.0001)
    }

    func testFixedPacingIgnoresPunctuation() {
        let duration = FixedPacing().duration(for: token("end.", sentence: true), wordsPerMinute: 600)
        XCTAssertEqual(duration, 0.1, accuracy: 0.0001)
    }
}

final class AppSettingsTests: XCTestCase {

    private nonisolated(unsafe) var suite: UserDefaults!
    private let suiteName = "SpeedReaderNotchTests"

    override func setUp() {
        super.setUp()
        suite = UserDefaults(suiteName: suiteName)
        suite.removePersistentDomain(forName: suiteName)
    }

    @MainActor
    func testDefaultsApplyWhenUnset() {
        let settings = AppSettings(defaults: suite)
        XCTAssertEqual(settings.wordsPerMinute, AppSettings.Default.wordsPerMinute)
        XCTAssertEqual(settings.rewindWordCount, AppSettings.Default.rewindWordCount)
        XCTAssertEqual(settings.highlightColorHex, AppSettings.Default.highlightColorHex)
    }

    @MainActor
    func testChangesPersistAcrossInstances() {
        let first = AppSettings(defaults: suite)
        first.wordsPerMinute = 450
        first.highlightColorHex = "#00FF00"

        let second = AppSettings(defaults: suite)
        XCTAssertEqual(second.wordsPerMinute, 450)
        XCTAssertEqual(second.highlightColorHex, "#00FF00")
    }

    @MainActor
    func testResetRestoresFactoryDefaults() {
        let settings = AppSettings(defaults: suite)
        settings.wordsPerMinute = 999
        settings.reset()
        XCTAssertEqual(settings.wordsPerMinute, AppSettings.Default.wordsPerMinute)
    }
}

final class ColorHexTests: XCTestCase {

    func testValidHexParses() {
        XCTAssertNotNil(SwiftUI.Color(hex: "#FF3B30"))
        XCTAssertNotNil(SwiftUI.Color(hex: "FF3B30"))
        XCTAssertNotNil(SwiftUI.Color(hex: "#FF3B30CC"))
    }

    func testInvalidHexReturnsNil() {
        XCTAssertNil(SwiftUI.Color(hex: "red"))
        XCTAssertNil(SwiftUI.Color(hex: "#FFF"))
        XCTAssertNil(SwiftUI.Color(hex: ""))
    }
}

import XCTest
@testable import AstroGrepCore

final class MatcherTests: XCTestCase {
    private func matcher(_ pattern: String, regex: Bool = false, caseSensitive: Bool = false, wholeWord: Bool = false) throws -> LineMatcher {
        try LineMatcher(pattern: pattern, useRegex: regex, caseSensitive: caseSensitive, wholeWord: wholeWord)
    }

    func testLiteralMatchRanges() throws {
        let m = try matcher("hello")
        let ranges = m.matchRanges(in: "say hello world")
        XCTAssertEqual(ranges, [TextRange(location: 4, length: 5)])
    }

    func testLiteralTreatsRegexCharactersLiterally() throws {
        let m = try matcher("a.b")
        XCTAssertTrue(m.matchRanges(in: "axb").isEmpty)
        XCTAssertEqual(m.matchRanges(in: "a.b"), [TextRange(location: 0, length: 3)])
    }

    func testCaseInsensitiveByDefault() throws {
        let m = try matcher("alpha")
        XCTAssertEqual(m.matchRanges(in: "ALPHA alpha Alpha").count, 3)
    }

    func testCaseSensitive() throws {
        let m = try matcher("alpha", caseSensitive: true)
        XCTAssertEqual(m.matchRanges(in: "ALPHA alpha Alpha"), [TextRange(location: 6, length: 5)])
    }

    func testRegex() throws {
        let m = try matcher("h[a-z]+o", regex: true)
        XCTAssertEqual(m.matchRanges(in: "hello world").count, 1)
        XCTAssertTrue(m.matchRanges(in: "hi there").isEmpty)
    }

    func testRegexMultipleMatchesPerLine() throws {
        let m = try matcher("\\d+", regex: true)
        let ranges = m.matchRanges(in: "a1 bb22 c333")
        XCTAssertEqual(ranges, [
            TextRange(location: 1, length: 1),
            TextRange(location: 5, length: 2),
            TextRange(location: 9, length: 3),
        ])
    }

    func testWholeWord() throws {
        let m = try matcher("cat", wholeWord: true)
        let ranges = m.matchRanges(in: "cat catalog scatter cat.")
        XCTAssertEqual(ranges.count, 2)
        XCTAssertEqual(ranges[0].location, 0)
        XCTAssertEqual(ranges[1].location, 20)
    }

    func testWholeWordWithRegex() throws {
        let m = try matcher("c[a-z]+t", regex: true, wholeWord: true)
        XCTAssertEqual(m.matchRanges(in: "cart carpet").count, 2)
        XCTAssertEqual(m.matchRanges(in: "cartoon").count, 0)
    }

    func testInvalidRegexThrows() {
        XCTAssertThrowsError(try matcher("([a-z", regex: true))
    }

    func testEmptyPatternThrows() {
        XCTAssertThrowsError(try matcher(""))
    }

    func testZeroLengthRegexMatchesIgnored() throws {
        let m = try matcher("^", regex: true)
        XCTAssertTrue(m.matchRanges(in: "abc").isEmpty)
        XCTAssertFalse(m.hasMatch(in: "abc"))
    }

    func testUnicodeLiteral() throws {
        let m = try matcher("測試")
        let ranges = m.matchRanges(in: "這是測試文字")
        XCTAssertEqual(ranges.count, 1)
        XCTAssertEqual(ranges[0].length, 2)
    }
}

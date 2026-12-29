import XCTest
@testable import AstroGrepCore

final class GlobTests: XCTestCase {
    func testSplitPatterns() {
        XCTAssertEqual(Glob.splitPatterns("*.swift; *.md,*.txt\n*.json、*.yml"),
                       ["*.swift", "*.md", "*.txt", "*.json", "*.yml"])
        XCTAssertEqual(Glob.splitPatterns("  ;; ,, "), [])
    }

    func testNormalizeFileType() {
        XCTAssertEqual(Glob.normalizeFileType(".swift"), "*.swift")
        XCTAssertEqual(Glob.normalizeFileType("swift"), "*.swift")
        XCTAssertEqual(Glob.normalizeFileType("*.swift"), "*.swift")
        XCTAssertEqual(Glob.normalizeFileType("*"), "*")
        XCTAssertEqual(Glob.normalizeFileType("*.*"), "*")
        XCTAssertEqual(Glob.normalizeFileType("file?.txt"), "file?.txt")
    }

    func testWildcardMatching() {
        XCTAssertTrue(Glob.matches("Foo.SWIFT", pattern: "*.swift"))
        XCTAssertTrue(Glob.matches("a.txt", pattern: "?.txt"))
        XCTAssertFalse(Glob.matches("ab.txt", pattern: "?.txt"))
        XCTAssertTrue(Glob.matches("anything", pattern: "*"))
        XCTAssertFalse(Glob.matches("notes.md", pattern: "*.txt"))
    }

    func testDotIsLiteral() {
        XCTAssertTrue(Glob.matches("a.txt", pattern: "*.txt"))
        XCTAssertFalse(Glob.matches("axtxt", pattern: "*.txt"))
    }

    func testMatchesAny() {
        XCTAssertTrue(Glob.matchesAny("main.swift", patterns: ["*.md", "*.swift"]))
        XCTAssertFalse(Glob.matchesAny("main.swift", patterns: ["*.md", "*.txt"]))
        XCTAssertFalse(Glob.matchesAny("main.swift", patterns: []))
    }
}

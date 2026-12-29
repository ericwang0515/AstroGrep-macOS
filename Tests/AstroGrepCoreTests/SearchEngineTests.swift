import XCTest
@testable import AstroGrepCore

final class SearchEngineTests: XCTestCase {
    /// 執行搜尋並收集結果
    private func run(_ options: SearchOptions, file: StaticString = #filePath, line: UInt = #line) async -> (summary: SearchSummary, results: [FileResult]) {
        let collector = Collector()
        let engine = SearchEngine()
        let summary = await engine.run(options: options,
                                       onResult: { await collector.add($0) },
                                       onProgress: { await collector.add($0) })
        let results = await collector.snapshot()
        return (summary, results)
    }

    func testBasicSearchWithContextMerging() async {
        let dir = TempDir()
        dir.write("a.txt", "alpha\nbeta\nalpha beta\n")
        dir.write("sub/b.md", "nothing\nalpha\n")
        dir.write("sub/c.txt", "no match\n")

        var o = SearchOptions(path: dir.url.path, pattern: "alpha")
        o.fileTypes = ["*.txt"]
        o.contextBefore = 1
        o.contextAfter = 1
        let (summary, results) = await run(o)

        XCTAssertNil(summary.errorMessage)
        XCTAssertEqual(summary.totalFiles, 2)
        XCTAssertEqual(summary.scannedFiles, 2)
        XCTAssertEqual(summary.matchedFiles, 1)
        XCTAssertEqual(summary.totalMatches, 2)
        XCTAssertEqual(results.count, 1)

        let r = results[0]
        XCTAssertEqual(r.fileName, "a.txt")
        XCTAssertEqual(r.matchCount, 2)
        XCTAssertEqual(r.matchLineNumbers, [1, 3])
        // 檔案共 3 行；兩個上下文區段 [0,1] 與 [1,2] 合併後為 0...2，且不重複
        XCTAssertEqual(r.lines.map(\.lineNumber), [1, 2, 3])
        XCTAssertEqual(r.lines.map(\.isMatch), [true, false, true])
        XCTAssertEqual(r.lines.map(\.text), ["alpha", "beta", "alpha beta"])
        XCTAssertEqual(r.lines[0].matchRanges, [TextRange(location: 0, length: 5)])
        XCTAssertTrue(r.lines[1].matchRanges.isEmpty)
        XCTAssertEqual(r.encodingName, "UTF-8")
    }

    func testNoContextOnlyMatchLines() async {
        let dir = TempDir()
        dir.write("a.txt", "one\ntwo\nthree\n")
        let o = SearchOptions(path: dir.url.path, pattern: "two")
        let (_, results) = await run(o)
        XCTAssertEqual(results.first?.lines.map(\.lineNumber), [2])
        XCTAssertEqual(results.first?.lines.first?.text, "two")
    }

    func testContextAtFileBoundaries() async {
        let dir = TempDir()
        dir.write("a.txt", "match\nx\ny\nz\n")
        var o = SearchOptions(path: dir.url.path, pattern: "match")
        o.contextBefore = 3
        o.contextAfter = 2
        let (_, results) = await run(o)
        XCTAssertEqual(results.first?.lines.map(\.lineNumber), [1, 2, 3])
    }

    func testRegexAndWholeWordOptions() async {
        let dir = TempDir()
        dir.write("a.txt", "cat catalog\nCAT\ndog\n")
        var o = SearchOptions(path: dir.url.path, pattern: "cat")
        o.wholeWord = true
        let (s1, r1) = await run(o)
        XCTAssertEqual(s1.totalMatches, 2)
        XCTAssertEqual(r1.first?.matchLineNumbers, [1, 2])

        var cs = SearchOptions(path: dir.url.path, pattern: "cat")
        cs.caseSensitive = true
        let (s2, _) = await run(cs)
        XCTAssertEqual(s2.totalMatches, 1)

        var rx = SearchOptions(path: dir.url.path, pattern: "^[a-z]+$")
        rx.useRegex = true
        rx.caseSensitive = true
        let (s3, r3) = await run(rx)
        // 只有 "dog" 整行符合（"cat catalog" 含空白、"CAT" 為大寫）
        XCTAssertEqual(s3.totalMatches, 1)
        XCTAssertEqual(r3.first?.matchLineNumbers, [3])
    }

    func testNonRecursive() async {
        let dir = TempDir()
        dir.write("top.txt", "needle\n")
        dir.write("sub/deep.txt", "needle\n")
        var o = SearchOptions(path: dir.url.path, pattern: "needle")
        o.recursive = false
        let (summary, results) = await run(o)
        XCTAssertEqual(summary.matchedFiles, 1)
        XCTAssertEqual(results.map(\.fileName), ["top.txt"])
    }

    func testExcludedDirsAndFiles() async {
        let dir = TempDir()
        dir.write("keep.txt", "needle\n")
        dir.write("skip.log", "needle\n")
        dir.write("node_modules/pkg.txt", "needle\n")
        var o = SearchOptions(path: dir.url.path, pattern: "needle")
        o.excludedDirs = ["node_modules"]
        o.excludedFiles = ["*.log"]
        let (summary, results) = await run(o)
        XCTAssertEqual(summary.matchedFiles, 1)
        XCTAssertEqual(results.map(\.fileName), ["keep.txt"])
    }

    func testBinaryFilesSkippedOrSearched() async {
        let dir = TempDir()
        dir.writeData("bin.dat", Data([0x00, 0x41, 0x00, 0x42, 0xFF, 0x00]))
        dir.write("text.txt", "ABC\n")

        var skip = SearchOptions(path: dir.url.path, pattern: "A")
        skip.skipBinary = true
        let (s1, r1) = await run(skip)
        XCTAssertEqual(s1.skippedFiles, 1)
        XCTAssertEqual(s1.matchedFiles, 1)
        XCTAssertEqual(r1.map(\.fileName), ["text.txt"])

        var all = SearchOptions(path: dir.url.path, pattern: "A")
        all.skipBinary = false
        let (s2, _) = await run(all)
        XCTAssertEqual(s2.skippedFiles, 0)
        XCTAssertEqual(s2.scannedFiles, 2)
    }

    func testBig5FileIsDecoded() async {
        let dir = TempDir()
        let ns = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.big5.rawValue))
        dir.write("big5.txt", "第一行\n繁體中文搜尋測試\n第三行\n", encoding: String.Encoding(rawValue: ns))
        var o = SearchOptions(path: dir.url.path, pattern: "搜尋")
        o.contextBefore = 1
        o.contextAfter = 1
        let (summary, results) = await run(o)
        XCTAssertEqual(summary.totalMatches, 1)
        guard let r = results.first else { return XCTFail("沒有結果") }
        XCTAssertEqual(r.encodingName, "Big5")
        XCTAssertEqual(r.lines.map(\.text), ["第一行", "繁體中文搜尋測試", "第三行"])
        XCTAssertEqual(r.lines[1].matchRanges, [TextRange(location: 4, length: 2)])
    }

    func testInvalidRegexReturnsErrorMessage() async {
        let dir = TempDir()
        dir.write("a.txt", "abc")
        var o = SearchOptions(path: dir.url.path, pattern: "([a-z")
        o.useRegex = true
        let (summary, results) = await run(o)
        XCTAssertNotNil(summary.errorMessage)
        XCTAssertTrue(summary.errorMessage?.contains("正規表示式") == true)
        XCTAssertTrue(results.isEmpty)
    }

    func testMissingDirectoryReturnsErrorMessage() async {
        let o = SearchOptions(path: "/definitely/not/here/\(UUID().uuidString)", pattern: "x")
        let (summary, _) = await run(o)
        XCTAssertNotNil(summary.errorMessage)
        XCTAssertTrue(summary.errorMessage?.contains("找不到資料夾") == true)
    }

    func testEmptyPatternReturnsErrorMessage() async {
        let dir = TempDir()
        let (summary, _) = await run(SearchOptions(path: dir.url.path, pattern: ""))
        XCTAssertNotNil(summary.errorMessage)
    }

    func testCRLFAndTrailingNewlineLineNumbers() async {
        let dir = TempDir()
        dir.write("crlf.txt", "first\r\nsecond needle\r\nthird\r\n")
        let (_, results) = await run(SearchOptions(path: dir.url.path, pattern: "needle"))
        let r = results.first
        XCTAssertEqual(r?.matchLineNumbers, [2])
        XCTAssertEqual(r?.lines.first?.text, "second needle")
    }

    func testCRLineEndings() async {
        let dir = TempDir()
        dir.write("cr.txt", "one\rtwo needle\rthree")
        let (_, results) = await run(SearchOptions(path: dir.url.path, pattern: "needle"))
        XCTAssertEqual(results.first?.matchLineNumbers, [2])
    }

    func testProgressIsReported() async {
        let dir = TempDir()
        for i in 0..<10 { dir.write("f\(i).txt", "line\nneedle \(i)\n") }
        let collector = Collector()
        let engine = SearchEngine()
        _ = await engine.run(options: SearchOptions(path: dir.url.path, pattern: "needle"),
                             onResult: { await collector.add($0) },
                             onProgress: { await collector.add($0) })
        let progress = await collector.progressEvents
        XCTAssertFalse(progress.isEmpty)
        XCTAssertEqual(progress.first?.total, 10)
        XCTAssertEqual(progress.last?.scanned, 10)
        XCTAssertEqual(progress.last?.matchedFiles, 10)
    }

    func testCancellation() async {
        let dir = TempDir()
        for i in 0..<60 { dir.write("f\(i).txt", String(repeating: "needle\n", count: 200)) }
        let engine = SearchEngine()
        let collector = Collector()
        let task = Task {
            await engine.run(options: SearchOptions(path: dir.url.path, pattern: "needle"),
                             onResult: { await collector.add($0) },
                             onProgress: { _ in })
        }
        task.cancel()
        let summary = await task.value
        XCTAssertTrue(summary.cancelled)
        XCTAssertEqual(summary.totalFiles, 60)
    }

    func testShowFileNamesOnly() async {
        let dir = TempDir()
        dir.write("a.txt", "needle\nother\nneedle again\n")
        var o = SearchOptions(path: dir.url.path, pattern: "needle")
        o.showFileNamesOnly = true
        let (summary, results) = await run(o)
        XCTAssertEqual(summary.matchedFiles, 1)
        XCTAssertEqual(summary.totalMatches, 2)
        XCTAssertEqual(results.first?.matchCount, 2)
        XCTAssertEqual(results.first?.matchLineNumbers, [1, 3])
        XCTAssertTrue(results.first?.lines.isEmpty == true)
    }

    func testNegationListsFilesWithoutPattern() async {
        let dir = TempDir()
        dir.write("has.txt", "needle here\n")
        dir.write("clean.md", "nothing here\nsecond line\n")
        var o = SearchOptions(path: dir.url.path, pattern: "needle")
        o.negate = true
        let (summary, results) = await run(o)
        XCTAssertEqual(summary.totalFiles, 2)
        XCTAssertEqual(summary.matchedFiles, 1)
        XCTAssertEqual(results.map(\.fileName), ["clean.md"])
        XCTAssertEqual(results.first?.matchCount, 0)
        XCTAssertTrue(results.first?.matchLineNumbers.isEmpty == true)
        // 否定搜尋的預覽顯示檔案開頭內容，但不標示符合
        XCTAssertEqual(results.first?.lines.map(\.text), ["nothing here", "second line"])
        XCTAssertTrue(results.first?.lines.allSatisfy { !$0.isMatch && $0.matchRanges.isEmpty } == true)
    }

    func testSplitLines() {
        XCTAssertEqual(SearchEngine.splitLines(""), [])
        XCTAssertEqual(SearchEngine.splitLines("a"), ["a"])
        XCTAssertEqual(SearchEngine.splitLines("a\n"), ["a"])
        XCTAssertEqual(SearchEngine.splitLines("a\n\n"), ["a", ""])
        XCTAssertEqual(SearchEngine.splitLines("a\nb"), ["a", "b"])
        XCTAssertEqual(SearchEngine.splitLines("a\r\nb\r\n"), ["a", "b"])
        XCTAssertEqual(SearchEngine.splitLines("\n"), [""])
    }
}

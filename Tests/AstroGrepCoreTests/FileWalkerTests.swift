import XCTest
@testable import AstroGrepCore

final class FileWalkerTests: XCTestCase {
    private func makeTree() -> TempDir {
        let dir = TempDir()
        dir.write("a.txt", "a")
        dir.write("b.md", "b")
        dir.write("sub/c.txt", "c")
        dir.write("sub/deep/e.txt", "e")
        dir.write(".hidden/d.txt", "d")
        dir.write(".hiddenfile.txt", "h")
        dir.write("node_modules/x.txt", "x")
        dir.write("sub/node_modules/y.txt", "y")
        return dir
    }

    private func names(_ entries: [FileEntry]) -> [String] {
        entries.map { $0.url.lastPathComponent }.sorted()
    }

    func testRecursiveWithTypeFilterAndExclusion() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.fileTypes = ["*.txt"]
        o.recursive = true
        o.excludedDirs = ["node_modules"]
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["a.txt", "c.txt", "e.txt"])
    }

    func testNonRecursive() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.recursive = false
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["a.txt", "b.md"])
    }

    func testIncludeHidden() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.fileTypes = ["*.txt"]
        o.excludedDirs = ["node_modules"]
        o.includeHidden = true
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), [".hiddenfile.txt", "a.txt", "c.txt", "d.txt", "e.txt"])
    }

    func testExcludedFiles() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.fileTypes = ["*.txt"]
        o.excludedDirs = ["node_modules"]
        o.excludedFiles = ["c.txt", "e.*"]
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["a.txt"])
    }

    func testAllFilesWhenNoTypes() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.recursive = false
        o.excludedDirs = []
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["a.txt", "b.md"])
    }

    func testMaxFileSize() {
        let dir = TempDir()
        dir.write("small.txt", "12345")
        dir.write("big.txt", String(repeating: "x", count: 100))
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.maxFileSize = 10
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["small.txt"])
    }

    func testSkipsPackages() {
        let dir = TempDir()
        dir.write("root.txt", "root")
        dir.write("Fake.app/Contents/info.txt", "inside")
        let o = SearchOptions(path: dir.url.path, pattern: "x")
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["root.txt"])
    }

    func testExcludedSizeOverRule() {
        let dir = TempDir()
        dir.write("small.txt", "12345")
        dir.write("big.txt", String(repeating: "x", count: 100))
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.maxFileSize = 0
        o.excludedSizeOverBytes = 50
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["small.txt"])
    }

    func testExcludedModifiedAfterRule() {
        let dir = TempDir()
        let old = dir.write("old.txt", "old")
        dir.write("new.txt", "new")
        let cutoff = Date().addingTimeInterval(-3600)
        // 把 old.txt 的修改時間設為兩小時前
        try? FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-7200)], ofItemAtPath: old.path)
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.excludedModifiedAfter = cutoff
        let result = FileWalker.collect(options: o)
        XCTAssertEqual(names(result), ["old.txt"])
    }

    func testExcludeReadOnlyRule() {
        let dir = TempDir()
        let writable = dir.write("writable.txt", "w")
        let readonly = dir.write("readonly.txt", "r")
        try? FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: readonly.path)
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.excludeReadOnly = true
        XCTAssertEqual(names(FileWalker.collect(options: o)), ["writable.txt"])
        o.excludeReadOnly = false
        XCTAssertEqual(names(FileWalker.collect(options: o)), ["readonly.txt", "writable.txt"])
        _ = writable
        // 還原權限，讓暫存資料夾可以正常刪除
        try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: readonly.path)
    }

    func testExcludedCountInWalkStats() {
        let dir = makeTree()
        var o = SearchOptions(path: dir.url.path, pattern: "x")
        o.fileTypes = ["*.txt"]
        o.excludedDirs = ["node_modules"]
        o.excludedFiles = ["c.txt"]
        let walk = FileWalker.collectWithStats(options: o)
        XCTAssertEqual(names(walk.entries), ["a.txt", "e.txt"])
        // 兩個 node_modules 資料夾（根目錄與 sub 下）加上 c.txt
        XCTAssertEqual(walk.excludedCount, 3)
    }

    func testMissingDirectoryReturnsEmpty() {
        let o = SearchOptions(path: "/nonexistent/\(UUID().uuidString)", pattern: "x")
        XCTAssertTrue(FileWalker.collect(options: o).isEmpty)
    }
}

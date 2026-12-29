import Foundation
import XCTest
@testable import AstroGrepCore

/// 測試用暫存資料夾，結束時自動刪除
final class TempDir {
    let url: URL

    init() {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("AstroGrepTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// 寫入檔案（自動建立上層資料夾）
    @discardableResult
    func write(_ relativePath: String, _ content: String, encoding: String.Encoding = .utf8) -> URL {
        let fileURL = url.appendingPathComponent(relativePath)
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? content.data(using: encoding)?.write(to: fileURL)
        return fileURL
    }

    @discardableResult
    func writeData(_ relativePath: String, _ data: Data) -> URL {
        let fileURL = url.appendingPathComponent(relativePath)
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL)
        return fileURL
    }
}

/// 收集引擎回呼的執行緒安全容器
actor Collector {
    var results: [FileResult] = []
    var progressEvents: [SearchProgress] = []

    func add(_ result: FileResult) { results.append(result) }
    func add(_ progress: SearchProgress) { progressEvents.append(progress) }
    func snapshot() -> [FileResult] { results }
}

import Foundation

// MARK: - 搜尋結果模型

/// 一行文字中符合的範圍（以 UTF-16 位移表示，對應 NSRegularExpression 的 NSRange）
public struct TextRange: Sendable, Equatable, Hashable {
    public var location: Int
    public var length: Int

    public init(location: Int, length: Int) {
        self.location = location
        self.length = length
    }
}

/// 預覽用的一行（可能是符合行，也可能是上下文行）
public struct DisplayLine: Sendable, Equatable, Identifiable {
    /// 檔內行號（從 1 開始），在單一檔案內唯一
    public var id: Int { lineNumber }
    public var lineNumber: Int
    public var text: String
    public var isMatch: Bool
    public var matchRanges: [TextRange]

    public init(lineNumber: Int, text: String, isMatch: Bool, matchRanges: [TextRange] = []) {
        self.lineNumber = lineNumber
        self.text = text
        self.isMatch = isMatch
        self.matchRanges = matchRanges
    }
}

/// 一個符合的檔案及其預覽內容
public struct FileResult: Sendable, Equatable, Identifiable {
    /// 以完整路徑作為唯一識別
    public var id: String { path }
    public var path: String
    public var fileName: String
    public var directory: String
    public var size: Int64
    public var modified: Date
    public var matchCount: Int
    public var matchLineNumbers: [Int]
    public var lines: [DisplayLine]
    public var encodingName: String

    /// 小寫副檔名（不含開頭的點），供列表顯示與排序使用
    public var fileExtension: String {
        (fileName as NSString).pathExtension.lowercased()
    }

    public init(path: String, fileName: String, directory: String, size: Int64, modified: Date,
                matchCount: Int, matchLineNumbers: [Int], lines: [DisplayLine], encodingName: String) {
        self.path = path
        self.fileName = fileName
        self.directory = directory
        self.size = size
        self.modified = modified
        self.matchCount = matchCount
        self.matchLineNumbers = matchLineNumbers
        self.lines = lines
        self.encodingName = encodingName
    }
}

/// 搜尋過程中的進度
public struct SearchProgress: Sendable, Equatable {
    public var scanned: Int = 0
    public var total: Int = 0
    public var matchedFiles: Int = 0
    public var totalMatches: Int = 0

    public init() {}
}

/// 搜尋結束後的摘要
public struct SearchSummary: Sendable, Equatable {
    public var totalFiles: Int = 0
    public var scannedFiles: Int = 0
    public var matchedFiles: Int = 0
    public var totalMatches: Int = 0
    /// 解碼失敗而被略過的檔案數（例如二進位檔）
    public var skippedFiles: Int = 0
    /// 被排除規則（資料夾、副檔名、大小、日期、唯讀）擋下的檔案與資料夾數
    public var excludedItems: Int = 0
    public var unreadableFiles: Int = 0
    public var cancelled: Bool = false
    public var elapsed: TimeInterval = 0
    public var errorMessage: String?

    public init() {}
}

import Foundation

/// 一次搜尋的所有設定
public struct SearchOptions: Sendable, Equatable {
    /// 要搜尋的資料夾（可含 ~）
    public var path: String
    /// 搜尋字串（正規表示式或純文字）
    public var pattern: String
    /// 檔案類型樣式，例如 ["*.swift", "*.md"]；空陣列或 ["*"] 代表所有檔案
    public var fileTypes: [String] = []
    public var useRegex: Bool = false
    public var caseSensitive: Bool = false
    public var wholeWord: Bool = false
    public var recursive: Bool = true
    public var includeHidden: Bool = false
    public var skipBinary: Bool = true
    public var contextBefore: Int = 0
    public var contextAfter: Int = 0
    /// 編碼選項 id，例如 "auto"、"utf-8"、"big5"
    public var encoding: String = "auto"
    /// 要排除的資料夾名稱樣式，例如 [".git", "node_modules"]
    public var excludedDirs: [String] = []
    /// 要排除的檔案名稱樣式，例如 ["*.min.js"]
    public var excludedFiles: [String] = []
    /// 最大檔案大小（位元組）；0 代表不限
    public var maxFileSize: Int = 2 * 1024 * 1024
    /// 只列出符合的檔案，不產生預覽內容（Show File Names Only）
    public var showFileNamesOnly: Bool = false
    /// 否定搜尋：列出「不含」搜尋字串的檔案（Negation）
    public var negate: Bool = false
    /// 大於此大小的檔案排除（位元組）；0 代表不套用。由排除規則的 Size 規則轉換而來
    public var excludedSizeOverBytes: Int = 0
    /// 修改時間晚於此時間的檔案排除。由排除規則的 Date Modified 規則轉換而來
    public var excludedModifiedAfter: Date?
    /// 排除唯讀檔案（Is ReadOnly 規則）
    public var excludeReadOnly: Bool = false

    public init(path: String, pattern: String) {
        self.path = path
        self.pattern = pattern
    }
}

import Foundation
import AstroGrepCore

// MARK: - 檔案類型群組

struct FileTypeGroup: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var name: String
    /// 以分號分隔的樣式字串，例如 "*.swift;*.md"
    var patterns: String

    init(id: UUID = UUID(), name: String, patterns: String) {
        self.id = id
        self.name = name
        self.patterns = patterns
    }
}

// MARK: - 排除規則（Exclusions 視窗）

enum ExclusionCategory: String, Codable, CaseIterable, Sendable {
    case file = "File"
    case directory = "Directory"
}

enum ExclusionType: String, Codable, CaseIterable, Sendable {
    case fileExtension = "Extension"
    case name = "Name"
    case size = "Size"
    case isBinary = "Is Binary"
    case dateModified = "Date Modified"
    case isReadOnly = "Is ReadOnly"

    /// 各類別可選的類型
    static func available(for category: ExclusionCategory) -> [ExclusionType] {
        category == .directory ? [.name] : [.fileExtension, .name, .size, .isBinary, .dateModified, .isReadOnly]
    }

    var isOptionEditable: Bool { self == .size || self == .dateModified }

    var defaultOption: ExclusionOption {
        isOptionEditable ? .greaterThan : .equals
    }

    /// 不需要值的類型（例如 Is Binary、Is ReadOnly）
    var needsValue: Bool { self != .isBinary && self != .isReadOnly }

    var valuePlaceholder: String {
        switch self {
        case .fileExtension: return ".png"
        case .name: return ".git"
        case .size: return "1 KB"
        case .dateModified: return "2/11/2010 4:08:51 PM"
        case .isBinary, .isReadOnly: return ""
        }
    }
}

enum ExclusionOption: String, Codable, CaseIterable, Sendable {
    case equals = "Equals"
    case greaterThan = "Greater Than"
}

/// 一條排除規則（對應原版 Exclusions 表格的一列）
struct ExclusionRule: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var enabled: Bool
    var category: ExclusionCategory
    var type: ExclusionType
    var value: String
    var option: ExclusionOption

    init(id: UUID = UUID(), enabled: Bool, category: ExclusionCategory, type: ExclusionType,
         value: String, option: ExclusionOption) {
        self.id = id
        self.enabled = enabled
        self.category = category
        self.type = type
        self.value = value
        self.option = option
    }

    /// 原版 AstroGrep 的預設排除清單（與截圖相同）
    static func defaults() -> [ExclusionRule] {
        var rules: [ExclusionRule] = []
        for ext in [".msi", ".sys", ".ppt", ".gif", ".jpg", ".jpeg", ".png", ".bmp", ".class", ".chm"] {
            rules.append(ExclusionRule(enabled: true, category: .file, type: .fileExtension, value: ext, option: .equals))
        }
        for dir in [".git", ".hg", ".svn", ".cvs", ".metadata", ".settings"] {
            rules.append(ExclusionRule(enabled: true, category: .directory, type: .name, value: dir, option: .equals))
        }
        rules.append(ExclusionRule(enabled: false, category: .file, type: .size, value: "1 KB", option: .greaterThan))
        rules.append(ExclusionRule(enabled: false, category: .file, type: .isBinary, value: "", option: .equals))
        rules.append(ExclusionRule(enabled: false, category: .file, type: .dateModified, value: "2/11/2010 4:08:51 PM", option: .greaterThan))
        rules.append(ExclusionRule(enabled: false, category: .file, type: .isReadOnly, value: "", option: .equals))
        rules.append(ExclusionRule(enabled: false, category: .file, type: .fileExtension, value: ".zip", option: .equals))
        return rules
    }
}

/// 解析排除規則 Value 欄位（大小與日期）
enum ExclusionValueParser {
    /// "1 KB"、"512 B"、"2.5 MB"、"1024" → 位元組數
    static func byteCount(_ text: String) -> Int? {
        let t = text.trimmingCharacters(in: .whitespaces).uppercased()
        guard !t.isEmpty else { return nil }
        var numberPart = t
        var multiplier = 1.0
        for (suffix, mult) in [("GB", 1024.0 * 1024 * 1024), ("MB", 1024.0 * 1024), ("KB", 1024.0), ("B", 1.0)] where t.hasSuffix(suffix) {
            numberPart = String(t.dropLast(suffix.count)).trimmingCharacters(in: .whitespaces)
            multiplier = mult
            break
        }
        guard let value = Double(numberPart), value >= 0 else { return nil }
        return Int(value * multiplier)
    }

    private static let dateFormats = [
        "M/d/yyyy h:mm:ss a", "M/d/yyyy H:mm:ss", "M/d/yyyy h:mm a", "M/d/yyyy",
        "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/M/d HH:mm",
    ]

    /// 支援 "2/11/2010 4:08:51 PM"、"2026-12-29 17:00" 等格式
    static func date(_ text: String) -> Date? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        for format in dateFormats {
            formatter.dateFormat = format
            if let date = formatter.date(from: t) { return date }
        }
        return nil
    }
}

// MARK: - 保存到磁碟的使用者設定

/// 所有會保存到 ~/Library/Application Support/AstroGrep/settings.json 的狀態
struct PersistedState: Codable, Equatable, Sendable {
    // 搜尋欄位（「Save search options on exit」取消時不保存）
    var searchPath: String = PersistedState.defaultSearchPath()
    var pattern: String = ""
    var fileTypesText: String = "*.*"
    var selectedGroupID: UUID? = PersistedState.allFilesGroupID
    var useRegex: Bool = false
    var caseSensitive: Bool = false
    var wholeWord: Bool = false
    var recursive: Bool = true
    var showFileNamesOnly: Bool = false
    var negation: Bool = false
    var showAllResultsAfterSearch: Bool = true
    var contextLines: Int = 5
    var encodingID: String = "auto"

    // 一般設定
    var fileTypeGroups: [FileTypeGroup] = PersistedState.defaultGroups()
    var exclusionRules: [ExclusionRule] = ExclusionRule.defaults()
    var recentPaths: [String] = []
    var recentPatterns: [String] = []
    var maxRecentPaths: Int = 15
    var editorCommand: String = ""
    var saveOptionsOnExit: Bool = true
    var promptOnExcludedOrError: Bool = false
    var showLineNumbers: Bool = true
    var wrapLongLines: Bool = true
    /// 結果清單欄寬（Name、File Extension、Date Modified、Size、Count；Located In 自動佔剩餘空間）
    var columnWidths: [Double] = PersistedState.defaultColumnWidths

    static let allFilesGroupID = UUID()
    static let defaultColumnWidths: [Double] = [138, 92, 142, 86, 56]

    init() {}

    // MARK: 預設值

    static func defaultSearchPath() -> String {
        let fm = FileManager.default
        if let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: docs.path, isDirectory: &isDir), isDir.boolValue {
                return docs.path
            }
        }
        return fm.homeDirectoryForCurrentUser.path
    }

    static func defaultGroups() -> [FileTypeGroup] {
        [
            FileTypeGroup(id: allFilesGroupID, name: "All Files", patterns: "*.*"),
            FileTypeGroup(name: "Source Code", patterns: "*.swift;*.m;*.mm;*.h;*.c;*.cpp;*.hpp;*.cs;*.java;*.kt;*.go;*.rs;*.py;*.rb;*.php;*.js;*.jsx;*.ts;*.tsx;*.html;*.css;*.scss;*.vue;*.svelte;*.sql;*.sh;*.zsh;*.lua;*.dart"),
            FileTypeGroup(name: "Documents & Data", patterns: "*.txt;*.md;*.rst;*.log;*.csv;*.tsv;*.json;*.xml;*.yaml;*.yml;*.toml;*.ini;*.cfg;*.conf;*.plist"),
            FileTypeGroup(name: "Web Pages", patterns: "*.html;*.htm;*.css;*.scss;*.js;*.ts;*.jsx;*.tsx;*.vue;*.php;*.jsp"),
        ]
    }

    // MARK: Codable（缺少的欄位沿用預設值，方便日後升級設定格式）

    private enum CodingKeys: String, CodingKey {
        case searchPath, pattern, fileTypesText, selectedGroupID
        case useRegex, caseSensitive, wholeWord, recursive, showFileNamesOnly, negation
        case showAllResultsAfterSearch, contextLines, encodingID
        case fileTypeGroups, exclusionRules, recentPaths, recentPatterns, maxRecentPaths
        case editorCommand, saveOptionsOnExit, promptOnExcludedOrError, showLineNumbers, wrapLongLines
        case columnWidths
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PersistedState()
        searchPath = try c.decodeIfPresent(String.self, forKey: .searchPath) ?? d.searchPath
        pattern = try c.decodeIfPresent(String.self, forKey: .pattern) ?? d.pattern
        fileTypesText = try c.decodeIfPresent(String.self, forKey: .fileTypesText) ?? d.fileTypesText
        selectedGroupID = c.contains(.selectedGroupID)
            ? try c.decodeIfPresent(UUID.self, forKey: .selectedGroupID)
            : d.selectedGroupID
        useRegex = try c.decodeIfPresent(Bool.self, forKey: .useRegex) ?? d.useRegex
        caseSensitive = try c.decodeIfPresent(Bool.self, forKey: .caseSensitive) ?? d.caseSensitive
        wholeWord = try c.decodeIfPresent(Bool.self, forKey: .wholeWord) ?? d.wholeWord
        recursive = try c.decodeIfPresent(Bool.self, forKey: .recursive) ?? d.recursive
        showFileNamesOnly = try c.decodeIfPresent(Bool.self, forKey: .showFileNamesOnly) ?? d.showFileNamesOnly
        negation = try c.decodeIfPresent(Bool.self, forKey: .negation) ?? d.negation
        showAllResultsAfterSearch = try c.decodeIfPresent(Bool.self, forKey: .showAllResultsAfterSearch) ?? d.showAllResultsAfterSearch
        contextLines = try c.decodeIfPresent(Int.self, forKey: .contextLines) ?? d.contextLines
        encodingID = try c.decodeIfPresent(String.self, forKey: .encodingID) ?? d.encodingID
        fileTypeGroups = try c.decodeIfPresent([FileTypeGroup].self, forKey: .fileTypeGroups) ?? d.fileTypeGroups
        exclusionRules = try c.decodeIfPresent([ExclusionRule].self, forKey: .exclusionRules) ?? d.exclusionRules
        recentPaths = try c.decodeIfPresent([String].self, forKey: .recentPaths) ?? d.recentPaths
        recentPatterns = try c.decodeIfPresent([String].self, forKey: .recentPatterns) ?? d.recentPatterns
        maxRecentPaths = try c.decodeIfPresent(Int.self, forKey: .maxRecentPaths) ?? d.maxRecentPaths
        editorCommand = try c.decodeIfPresent(String.self, forKey: .editorCommand) ?? d.editorCommand
        saveOptionsOnExit = try c.decodeIfPresent(Bool.self, forKey: .saveOptionsOnExit) ?? d.saveOptionsOnExit
        promptOnExcludedOrError = try c.decodeIfPresent(Bool.self, forKey: .promptOnExcludedOrError) ?? d.promptOnExcludedOrError
        showLineNumbers = try c.decodeIfPresent(Bool.self, forKey: .showLineNumbers) ?? d.showLineNumbers
        wrapLongLines = try c.decodeIfPresent(Bool.self, forKey: .wrapLongLines) ?? d.wrapLongLines
        let widths = try c.decodeIfPresent([Double].self, forKey: .columnWidths) ?? d.columnWidths
        columnWidths = (widths.count == 5 && widths.allSatisfy { $0.isFinite && $0 > 0 }) ? widths : d.columnWidths
    }

    // MARK: 讀寫

    static func storeURL() -> URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("AstroGrep", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    /// 將搜尋欄位重設為預設值（「Save search options on exit」未勾選時使用）
    mutating func resetSearchFields() {
        let d = PersistedState()
        searchPath = d.searchPath
        pattern = d.pattern
        fileTypesText = d.fileTypesText
        selectedGroupID = d.selectedGroupID
        useRegex = d.useRegex
        caseSensitive = d.caseSensitive
        wholeWord = d.wholeWord
        recursive = d.recursive
        showFileNamesOnly = d.showFileNamesOnly
        negation = d.negation
        showAllResultsAfterSearch = d.showAllResultsAfterSearch
        contextLines = d.contextLines
        encodingID = d.encodingID
    }

    static func load() -> PersistedState {
        let url = storeURL()
        guard let data = try? Data(contentsOf: url) else { return PersistedState() }
        guard var loaded = try? JSONDecoder().decode(PersistedState.self, from: data) else { return PersistedState() }
        // 未勾選「Save search options on exit.」時，下次啟動不還原搜尋欄位
        if !loaded.saveOptionsOnExit { loaded.resetSearchFields() }
        return loaded
    }

    func save() {
        // 煙霧測試模式不寫入真實設定檔
        if ProcessInfo.processInfo.environment["ASTROGREP_NO_SAVE"] == "1" { return }
        let url = PersistedState.storeURL()
        do {
            var output = self
            if !output.saveOptionsOnExit { output.resetSearchFields() }
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(output)
            try data.write(to: url, options: .atomic)
        } catch {
            // 儲存失敗不影響搜尋功能，僅忽略
        }
    }

    // MARK: 最近使用

    mutating func recordSearch(path: String, pattern: String) {
        let limit = max(1, min(maxRecentPaths, 100))
        recentPaths.removeAll { $0 == path }
        recentPaths.insert(path, at: 0)
        if recentPaths.count > limit { recentPaths = Array(recentPaths.prefix(limit)) }

        recentPatterns.removeAll { $0 == pattern }
        recentPatterns.insert(pattern, at: 0)
        if recentPatterns.count > limit { recentPatterns = Array(recentPatterns.prefix(limit)) }
    }

    // MARK: 產生搜尋選項

    func makeOptions() -> SearchOptions {
        var o = SearchOptions(path: searchPath.trimmingCharacters(in: .whitespacesAndNewlines),
                              pattern: pattern.trimmingCharacters(in: .newlines))
        o.fileTypes = Glob.splitPatterns(fileTypesText).map(Glob.normalizeFileType)
        o.useRegex = useRegex
        o.caseSensitive = caseSensitive
        o.wholeWord = wholeWord
        o.recursive = recursive
        o.includeHidden = false
        o.skipBinary = false      // 由排除規則的「Is Binary」決定
        o.maxFileSize = 0         // 由排除規則的「Size」決定
        o.contextBefore = max(0, min(contextLines, 200))
        o.contextAfter = max(0, min(contextLines, 200))
        o.encoding = encodingID
        o.showFileNamesOnly = showFileNamesOnly
        o.negate = negation

        // 將啟用中的排除規則轉換成搜尋引擎可用的條件
        for rule in exclusionRules where rule.enabled {
            let value = rule.value.trimmingCharacters(in: .whitespaces)
            switch (rule.category, rule.type) {
            case (.directory, .name):
                if !value.isEmpty { o.excludedDirs.append(value) }
            case (.file, .fileExtension):
                if !value.isEmpty {
                    let ext = value.hasPrefix(".") ? value : "." + value
                    o.excludedFiles.append("*" + ext)
                }
            case (.file, .name):
                if !value.isEmpty { o.excludedFiles.append(value) }
            case (.file, .size):
                if rule.option == .greaterThan, let bytes = ExclusionValueParser.byteCount(value), bytes > 0 {
                    o.excludedSizeOverBytes = o.excludedSizeOverBytes > 0 ? min(o.excludedSizeOverBytes, bytes) : bytes
                }
            case (.file, .isBinary):
                o.skipBinary = true
            case (.file, .dateModified):
                if rule.option == .greaterThan, let date = ExclusionValueParser.date(value) {
                    if let existing = o.excludedModifiedAfter {
                        o.excludedModifiedAfter = min(existing, date)
                    } else {
                        o.excludedModifiedAfter = date
                    }
                }
            case (.file, .isReadOnly):
                o.excludeReadOnly = true
            default:
                break
            }
        }
        return o
    }
}

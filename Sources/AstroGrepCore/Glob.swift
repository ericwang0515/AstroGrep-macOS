import Foundation

/// 簡單的 glob 樣式工具（* 與 ?），用於檔案類型與排除規則
public enum Glob {
    /// 將 glob 轉為完整的正規表示式（預設忽略大小寫）
    public static func regex(for pattern: String, caseSensitive: Bool = false) -> NSRegularExpression? {
        let p = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return nil }
        if p == "*" { return try? NSRegularExpression(pattern: ".*") }
        var out = "^"
        for ch in p {
            switch ch {
            case "*": out += ".*"
            case "?": out += "."
            default: out += NSRegularExpression.escapedPattern(for: String(ch))
            }
        }
        out += "$"
        return try? NSRegularExpression(pattern: out, options: caseSensitive ? [] : [.caseInsensitive])
    }

    /// 檔名是否符合樣式（"*" 代表全部）
    public static func matches(_ name: String, pattern: String) -> Bool {
        let p = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        if p == "*" { return true }
        guard let re = regex(for: p) else { return false }
        let ns = name as NSString
        return re.firstMatch(in: name, range: NSRange(location: 0, length: ns.length)) != nil
    }

    public static func matchesAny(_ name: String, patterns: [String]) -> Bool {
        patterns.contains { matches(name, pattern: $0) }
    }

    /// 拆分以分號、逗號或換行分隔的樣式字串
    public static func splitPatterns(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == ";" || $0 == "," || $0 == "\n" || $0 == "\r" || $0 == "、" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// 將使用者輸入的檔案類型正規化：".swift" 或 "swift" → "*.swift"；含萬用字元或 "*" 則原樣保留
    public static func normalizeFileType(_ pattern: String) -> String {
        let t = pattern.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return t }
        // Windows 風格的 "*.*" 代表所有檔案（包含沒有副檔名的檔案）
        if t == "*.*" { return "*" }
        if t == "*" || t.contains("*") || t.contains("?") { return t }
        if t.hasPrefix(".") { return "*" + t }
        return "*." + t
    }
}

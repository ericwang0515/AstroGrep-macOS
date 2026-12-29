import Foundation

/// 建立正規表示式失敗時拋出的錯誤
public struct RegexBuildError: Error, LocalizedError {
    public let message: String
    public var errorDescription: String? { message }

    public init(message: String) {
        self.message = message
    }
}

/// 以行為單位比對文字（執行緒安全，可供多個任務同時使用）
public final class LineMatcher: @unchecked Sendable {
    private let regex: NSRegularExpression

    /// - Parameters:
    ///   - pattern: 使用者輸入的搜尋字串
    ///   - useRegex: 是否視為正規表示式
    ///   - caseSensitive: 是否區分大小寫
    ///   - wholeWord: 是否只符合完整單字（前後不可為字母、數字、底線或 CJK 字元）
    public init(pattern: String, useRegex: Bool, caseSensitive: Bool, wholeWord: Bool) throws {
        guard !pattern.isEmpty else {
            throw RegexBuildError(message: "搜尋字串不可為空")
        }
        var body = useRegex ? pattern : NSRegularExpression.escapedPattern(for: pattern)
        if wholeWord {
            body = "(?<![\\p{L}\\p{N}_])(?:" + body + ")(?![\\p{L}\\p{N}_])"
        }
        var options: NSRegularExpression.Options = []
        if !caseSensitive { options.insert(.caseInsensitive) }
        do {
            regex = try NSRegularExpression(pattern: body, options: options)
        } catch {
            throw RegexBuildError(message: error.localizedDescription)
        }
    }

    /// 回傳一行中所有符合的範圍（忽略零長度符合）
    public func matchRanges(in line: String) -> [TextRange] {
        let ns = line as NSString
        let full = NSRange(location: 0, length: ns.length)
        let matches = regex.matches(in: line, options: [], range: full)
        var result: [TextRange] = []
        for m in matches where m.range.length > 0 {
            result.append(TextRange(location: m.range.location, length: m.range.length))
        }
        return result
    }

    /// 是否至少有一筆符合
    public func hasMatch(in line: String) -> Bool {
        let ns = line as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard let m = regex.firstMatch(in: line, options: [], range: full) else { return false }
        // 零長度符合不算（例如正規表示式 "^"）
        if m.range.length > 0 { return true }
        return regex.matches(in: line, options: [], range: full).contains { $0.range.length > 0 }
    }
}

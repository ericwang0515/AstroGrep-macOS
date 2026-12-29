import Foundation
import UniformTypeIdentifiers
import AstroGrepCore

/// 匯出格式
enum ExportFormat: String, CaseIterable, Sendable {
    case csv
    case html
    case text

    var displayName: String {
        switch self {
        case .csv: return "CSV"
        case .html: return "HTML"
        case .text: return "Text"
        }
    }

    var fileExtension: String {
        switch self {
        case .csv: return "csv"
        case .html: return "html"
        case .text: return "txt"
        }
    }

    var contentType: UTType {
        switch self {
        case .csv: return .commaSeparatedText
        case .html: return .html
        case .text: return .plainText
        }
    }
}

/// 將搜尋結果轉成 CSV / HTML / 純文字
enum Exporter {
    static func data(results: [FileResult], format: ExportFormat, options: SearchOptions, date: Date = Date()) -> Data {
        let string: String
        switch format {
        case .csv: string = csv(results)
        case .html: string = html(results, options: options, date: date)
        case .text: string = text(results, options: options, date: date)
        }
        return Data(string.utf8)
    }

    // MARK: - CSV

    static func csv(_ results: [FileResult]) -> String {
        var out = "File,Folder,Line,Type,Content\n"
        for r in results {
            for line in r.lines {
                let kind = line.isMatch ? "Match" : "Context"
                let fields = [r.path, r.directory, String(line.lineNumber), kind, line.text]
                out += fields.map(csvField).joined(separator: ",") + "\n"
            }
        }
        return out
    }

    private static func csvField(_ value: String) -> String {
        "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: - 純文字

    static func text(_ results: [FileResult], options: SearchOptions, date: Date) -> String {
        var out = "AstroGrep Search Results\n"
        out += "Search text: \(options.pattern)\n"
        out += "Search path: \(options.path)\n"
        out += "Generated: \(Formatters.winDate(date))\n"
        out += "Matches: \(results.count) file(s), \(results.reduce(0) { $0 + $1.matchCount }) match(es)\n"
        for r in results {
            out += "\n\(r.path) (\(r.matchCount) match(es), \(r.encodingName))\n"
            for line in r.lines {
                let marker = line.isMatch ? ":" : "-"
                out += String(format: "%5d%@ ", line.lineNumber, marker) + line.text + "\n"
            }
        }
        return out
    }

    // MARK: - HTML

    static func html(_ results: [FileResult], options: SearchOptions, date: Date) -> String {
        var out = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <title>AstroGrep Search Results</title>
        <style>
        :root { color-scheme: light dark; }
        body { font-family: -apple-system, "Helvetica Neue", sans-serif; margin: 32px auto; max-width: 1080px; padding: 0 20px; line-height: 1.5; color: #1d1d1f; background: #ffffff; }
        h1 { font-size: 22px; margin: 0 0 6px; }
        .meta { color: #6e6e73; font-size: 13px; margin-bottom: 24px; }
        .meta code { font-family: ui-monospace, Menlo, monospace; background: rgba(127,127,127,0.15); padding: 1px 5px; border-radius: 4px; }
        section.file { margin: 0 0 26px; }
        h2 { font-size: 15px; margin: 0 0 2px; word-break: break-all; }
        h2 .count { font-weight: normal; color: #6e6e73; font-size: 12px; margin-left: 8px; }
        .path { color: #6e6e73; font-size: 12px; margin-bottom: 8px; word-break: break-all; }
        table { border-collapse: collapse; width: 100%; background: rgba(127,127,127,0.07); border-radius: 8px; overflow: hidden; }
        td { padding: 1px 10px; vertical-align: top; font-family: ui-monospace, Menlo, monospace; font-size: 12.5px; white-space: pre-wrap; word-break: break-all; }
        td.ln { width: 1%; min-width: 44px; text-align: right; color: #8e8e93; user-select: none; }
        tr.match td.code { color: inherit; font-weight: 600; }
        tr.context td.code { color: #8e8e93; }
        mark { background: #ffa900; color: #ffffff; border-radius: 3px; padding: 0 1px; }
        @media (prefers-color-scheme: dark) {
          body { color: #f5f5f7; background: #1e1e1e; }
          .meta, .path, h2 .count, tr.context td.code, td.ln { color: #98989d; }
          table { background: rgba(255,255,255,0.07); }
        }
        </style>
        </head>
        <body>
        <h1>AstroGrep Search Results</h1>
        <div class="meta">Search text: <code>\(escapeHTML(options.pattern))</code>　·　Path: <code>\(escapeHTML(options.path))</code>　·　\(escapeHTML(Formatters.winDate(date)))　·　\(results.count) file(s), \(results.reduce(0) { $0 + $1.matchCount }) match(es)</div>

        """
        for r in results {
            out += "<section class=\"file\">\n"
            out += "<h2>\(escapeHTML(r.fileName))<span class=\"count\">\(r.matchCount) match(es)</span></h2>\n"
            out += "<div class=\"path\">\(escapeHTML(r.directory))　·　\(escapeHTML(r.encodingName))</div>\n"
            out += "<table>\n"
            for line in r.lines {
                let cls = line.isMatch ? "match" : "context"
                out += "<tr class=\"\(cls)\"><td class=\"ln\">\(line.lineNumber)</td><td class=\"code\">\(htmlLine(line))</td></tr>\n"
            }
            out += "</table>\n</section>\n"
        }
        out += "</body>\n</html>\n"
        return out
    }

    /// 將一行轉為 HTML，並以 <mark> 標出符合範圍
    static func htmlLine(_ line: DisplayLine) -> String {
        let ns = line.text as NSString
        let full = ns.length
        var out = ""
        var cursor = 0
        let ranges = line.matchRanges
            .filter { $0.length > 0 && $0.location >= 0 && $0.location + $0.length <= full }
            .sorted { $0.location < $1.location }
        for r in ranges where r.location >= cursor {
            if r.location > cursor {
                out += escapeHTML(ns.substring(with: NSRange(location: cursor, length: r.location - cursor)))
            }
            out += "<mark>" + escapeHTML(ns.substring(with: NSRange(location: r.location, length: r.length))) + "</mark>"
            cursor = r.location + r.length
        }
        if cursor < full {
            out += escapeHTML(ns.substring(with: NSRange(location: cursor, length: full - cursor)))
        }
        return out.isEmpty ? "&nbsp;" : out
    }

    static func escapeHTML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

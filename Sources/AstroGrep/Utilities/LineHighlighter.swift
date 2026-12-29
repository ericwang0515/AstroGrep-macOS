import SwiftUI
import AstroGrepCore

/// 將預覽行轉為帶有高亮的 AttributedString（仿原版：上下文灰色、符合行黑色粗體、符合文字橘底白字）
enum LineHighlighter {
    static let fontSize: CGFloat = 13

    static func attributed(_ line: DisplayLine) -> AttributedString {
        var attr = AttributedString(line.text.isEmpty ? " " : line.text)
        if line.isMatch {
            attr.font = .system(size: fontSize, weight: .bold, design: .monospaced)
            attr.foregroundColor = Color.black
        } else {
            attr.font = .system(size: fontSize, design: .monospaced)
            attr.foregroundColor = WinTheme.contextText
        }

        let fullLength = (line.text as NSString).length
        for r in line.matchRanges where r.length > 0 {
            // 保險：範圍必須落在這一行內
            guard r.location >= 0, r.location + r.length <= fullLength else { continue }
            guard let stringRange = Range(NSRange(location: r.location, length: r.length), in: line.text),
                  let attrRange = Range(stringRange, in: attr) else { continue }
            attr[attrRange].backgroundColor = WinTheme.highlight
            attr[attrRange].foregroundColor = Color.white
        }
        return attr
    }
}

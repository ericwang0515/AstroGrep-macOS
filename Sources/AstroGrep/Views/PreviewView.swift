import SwiftUI
import AppKit
import AstroGrepCore

/// 下方預覽區（倣原版：白底、粗體等寬字、灰色行號與上下文、符合文字橘底白字）
/// - 雙擊任一行：以編輯器開啟該檔案並跳到該行行號
/// - 關閉 Word Wrap 時：不截斷長行，改以水平捲動檢視完整內容
struct PreviewView: View {
    @EnvironmentObject private var model: AppModel
    @State private var matchIndex = 0
    @State private var scrollRequest: ScrollRequest?

    /// 每次要求捲動都帶新的 id，確保捲到同一行時仍會觸發 onChange
    private struct ScrollRequest: Equatable {
        let id = UUID()
        let line: Int
    }

    private var file: FileResult? { model.selectedResult }

    var body: some View {
        Group {
            if let file {
                content(file)
            } else {
                Color.white
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
        .onChange(of: model.selectedPath) { _, _ in
            matchIndex = 0
        }
        .onReceive(NotificationCenter.default.publisher(for: .astroNextMatch)) { _ in
            step(1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .astroPrevMatch)) { _ in
            step(-1)
        }
    }

    // MARK: - 內容

    private func content(_ file: FileResult) -> some View {
        let wrap = model.state.wrapLongLines
        let showLineNumbers = model.state.showLineNumbers
        let numberWidth = lineNumberColumnWidth(for: file)
        return ScrollViewReader { proxy in
            // 關閉 Word Wrap 時同時允許水平與垂直捲動；開啟時只垂直捲動並自動折行
            ScrollView(wrap ? [.vertical] : [.vertical, .horizontal]) {
                VStack(alignment: .leading, spacing: 0) {
                    // 頂端錨點：切換檔案時捲回最上面
                    Color.clear.frame(width: 1, height: 0).id("top")
                    Text(file.path)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.black)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: !wrap, vertical: wrap)
                        .padding(.bottom, 16)
                    ForEach(file.lines) { line in
                        PreviewRow(file: file, line: line, showLineNumber: showLineNumbers,
                                   numberWidth: numberWidth, wrap: wrap)
                            .id(line.lineNumber)
                    }
                }
                .padding(.leading, 6)
                .padding(.trailing, 12)
                .padding(.top, 8)
                .padding(.bottom, 12)
                // 自動換行時填滿可視寬度（文字才會折行）；不換行時依內容實際寬度，讓水平捲軸可捲到最右邊
                .frame(maxWidth: wrap ? .infinity : nil, alignment: .leading)
            }
            .background(Color.white)
            // 換檔案或切換顯示選項時重建捲動視圖，讓水平／垂直位置回到原點
            .id("\(file.path)|\(wrap)|\(showLineNumbers)")
            .task(id: "\(file.path)|\(wrap)|\(showLineNumbers)") {
                try? await Task.sleep(nanoseconds: 30_000_000)
                guard !Task.isCancelled else { return }
                proxy.scrollTo("top", anchor: .top)
            }
            .onChange(of: scrollRequest) { _, request in
                guard let request else { return }
                withAnimation(.easeInOut(duration: 0.12)) {
                    proxy.scrollTo(request.line, anchor: .center)
                }
            }
        }
    }

    /// 行號欄寬度：依檔案最大行號的位數計算（4 位數以上自動加寬，避免行號被擠到折行）
    private func lineNumberColumnWidth(for file: FileResult) -> CGFloat {
        let maxLineNumber = file.lines.last?.lineNumber ?? 1
        let digits = max(1, String(maxLineNumber).count)
        // 等寬字 13pt 的數字寬度約 7.8pt，取 8.3pt 留餘裕；最少 30pt（兩位數）
        return max(30, CGFloat(digits) * 8.3 + 4)
    }

    // MARK: - 符合導覽（⌘G／⇧⌘G）

    private func clampedIndex(_ file: FileResult) -> Int {
        guard !file.matchLineNumbers.isEmpty else { return 0 }
        return min(max(matchIndex, 0), file.matchLineNumbers.count - 1)
    }

    private func step(_ delta: Int) {
        guard let file, !file.matchLineNumbers.isEmpty else { return }
        let count = file.matchLineNumbers.count
        let current = clampedIndex(file)
        matchIndex = (current + delta + count) % count
        scrollRequest = ScrollRequest(line: file.matchLineNumbers[matchIndex])
    }
}

/// 預覽區的單行：雙擊以編輯器開啟並跳到這一行
private struct PreviewRow: View {
    @EnvironmentObject private var model: AppModel
    let file: FileResult
    let line: DisplayLine
    let showLineNumber: Bool
    let numberWidth: CGFloat
    let wrap: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if showLineNumber {
                // Text(verbatim:) 避免 SwiftUI 對數字套用千分位逗號（1000 → "1,000"）
                Text(verbatim: "\(line.lineNumber)")
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(WinTheme.lineNumber)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(width: numberWidth, alignment: .trailing)
                    .padding(.trailing, 6)
            }
            lineText
        }
        .padding(.bottom, 0.5)
        .contentShape(Rectangle())
        // 雙擊：以編輯器開啟此檔案並跳到這一行（含檔名與行號）
        .onTapGesture(count: 2) {
            model.openInEditor(file, line: line.lineNumber)
        }
        .help("Double-click to open \(file.fileName) at line \(String(line.lineNumber))")
        .contextMenu {
            Button {
                model.openInEditor(file, line: line.lineNumber)
            } label: {
                Text(verbatim: "Open in Editor (\(file.fileName), Line \(line.lineNumber))")
            }
            Button("Open with Default Program") {
                model.openWithDefaultApp(file)
            }
            Divider()
            Button("Copy Line") {
                model.copyToClipboard(line.text)
            }
        }
    }

    @ViewBuilder
    private var lineText: some View {
        let attributed = LineHighlighter.attributed(line)
        if wrap {
            // 自動換行：限制在可視寬度內折行
            Text(attributed)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            // 不換行：保持完整單行寬度（不截斷），由外層 ScrollView 水平捲動
            Text(attributed)
                .fixedSize(horizontal: true, vertical: false)
        }
    }
}

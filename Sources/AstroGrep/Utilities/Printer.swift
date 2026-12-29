import AppKit
import AstroGrepCore

/// 使用 macOS 列印面板列印搜尋結果（可選全部結果、目前選取的檔案或純檔案清單）
@MainActor
enum Printer {
    /// 開啟「頁面設定」對話框
    static func pageSetup() {
        NSPageLayout().runModal(with: NSPrintInfo.shared)
    }

    static func printResults(results: [FileResult], options: SearchOptions, mode: PrintMode, selected: FileResult?) {
        let target: [FileResult]
        switch mode {
        case .all, .fileList:
            target = results
        case .selected:
            target = selected.map { [$0] } ?? results
        }
        guard !target.isEmpty else { return }

        let printInfo = NSPrintInfo.shared.copy() as! NSPrintInfo
        printInfo.topMargin = 36
        printInfo.bottomMargin = 36
        printInfo.leftMargin = 36
        printInfo.rightMargin = 36
        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .automatic
        printInfo.isHorizontallyCentered = false
        printInfo.isVerticallyCentered = false
        let contentWidth = max(printInfo.paperSize.width - printInfo.leftMargin - printInfo.rightMargin, 240)

        let content = buildContent(results: target, options: options, width: contentWidth, fileListOnly: mode == .fileList)

        // 建立寬度固定、高度等於內文高度的 NSTextView，讓列印作業自動分頁
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: contentWidth, height: 20))
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: contentWidth, height: .greatestFiniteMagnitude)
        textView.textStorage?.setAttributedString(content)
        if let layoutManager = textView.layoutManager, let container = textView.textContainer {
            layoutManager.ensureLayout(for: container)
            let used = layoutManager.usedRect(for: container)
            textView.frame = NSRect(x: 0, y: 0, width: contentWidth, height: max(used.height, 20))
        }

        let operation = NSPrintOperation(view: textView, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.run()
    }

    /// 產生要列印的富文字內容
    static func buildContent(results: [FileResult], options: SearchOptions, width: CGFloat, fileListOnly: Bool = false) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let ink = NSColor.black
        let gray = NSColor(calibratedWhite: 0.42, alpha: 1)

        let titleStyle = NSMutableParagraphStyle()
        titleStyle.paragraphSpacing = 4
        out.append(NSAttributedString(string: "AstroGrep Search Results\n", attributes: [
            .font: NSFont.boldSystemFont(ofSize: 16),
            .foregroundColor: ink,
            .paragraphStyle: titleStyle,
        ]))

        let meta = "Search text: \(options.pattern)\nSearch path: \(options.path)\nPrinted: \(Formatters.winDate(Date()))　·　\(results.count) file(s), \(results.reduce(0) { $0 + $1.matchCount }) match(es)\n"
        let metaStyle = NSMutableParagraphStyle()
        metaStyle.paragraphSpacing = 10
        metaStyle.lineBreakMode = .byCharWrapping
        out.append(NSAttributedString(string: meta, attributes: [
            .font: NSFont.systemFont(ofSize: 10),
            .foregroundColor: gray,
            .paragraphStyle: metaStyle,
        ]))

        let mono = NSFont.monospacedSystemFont(ofSize: 9.5, weight: .regular)
        let monoBold = NSFont.monospacedSystemFont(ofSize: 9.5, weight: .semibold)

        let headerStyle = NSMutableParagraphStyle()
        headerStyle.paragraphSpacingBefore = 10
        headerStyle.paragraphSpacing = 2
        headerStyle.lineBreakMode = .byCharWrapping

        let codeStyle = NSMutableParagraphStyle()
        codeStyle.lineBreakMode = .byCharWrapping
        codeStyle.lineSpacing = 1

        if fileListOnly {
            // 只列檔案路徑
            for result in results {
                out.append(NSAttributedString(string: "\(result.path)\n", attributes: [
                    .font: mono, .foregroundColor: ink, .paragraphStyle: codeStyle,
                ]))
            }
            return out
        }

        for result in results {
            let header = "\n\(result.path) (\(result.matchCount) match(es), \(result.encodingName))\n"
            out.append(NSAttributedString(string: header, attributes: [
                .font: monoBold, .foregroundColor: ink, .paragraphStyle: headerStyle,
            ]))
            for line in result.lines {
                let number = String(format: "%5d", line.lineNumber)
                let marker = line.isMatch ? ":" : "-"
                let text = "\(number)\(marker) \(line.text)\n"
                out.append(NSAttributedString(string: text, attributes: [
                    .font: mono,
                    .foregroundColor: line.isMatch ? ink : gray,
                    .paragraphStyle: codeStyle,
                ]))
            }
        }
        return out
    }
}

import SwiftUI
import AppKit
import AstroGrepCore

/// 開發用煙霧測試：設定 ASTROGREP_SMOKE_DIR 後，以真實 UI 執行一次搜尋並把畫面快照存成 PNG。
/// 環境變數：
///   ASTROGREP_SMOKE_DIR      要搜尋的資料夾（必須設定才會啟用）
///   ASTROGREP_SMOKE_PATTERN  搜尋字串（預設 "test"）
///   ASTROGREP_SMOKE_OUT      快照輸出路徑
///   ASTROGREP_SMOKE_VIEW     main（預設）／exclusions／options／about／print／groups
@MainActor
enum SmokeTest {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.environment["ASTROGREP_SMOKE_DIR"] != nil
    }

    static func runIfRequested() {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["ASTROGREP_SMOKE_DIR"] else { return }
        let pattern = env["ASTROGREP_SMOKE_PATTERN"] ?? "test"
        let outPath = env["ASTROGREP_SMOKE_OUT"] ?? (NSTemporaryDirectory() + "astrogrep-smoke.png")
        let viewName = env["ASTROGREP_SMOKE_VIEW"] ?? "main"

        // 動作測試（不開畫面）
        if let action = env["ASTROGREP_SMOKE_ACTION"] {
            switch action {
            case "editor-fail":
                // 故意設定不存在的編輯器指令，確認失敗時會回報錯誤訊息並提供預設程式開啟
                let model = AppModel(state: PersistedState())
                model.state.editorCommand = "definitely-not-an-editor-xyz --goto \"{file}:{line}\""
                let result = FileResult(path: dir + "/readme.txt", fileName: "readme.txt", directory: dir,
                                        size: 95, modified: Date(), matchCount: 1, matchLineNumbers: [2],
                                        lines: [], encodingName: "UTF-8")
                model.openInEditor(result, line: 2)
                Task { @MainActor in
                    var waited = 0.0
                    while model.alertMessage == nil && waited < 5 {
                        try? await Task.sleep(nanoseconds: 100_000_000)
                        waited += 0.1
                    }
                    let message = (model.alertMessage ?? "nil").replacingOccurrences(of: "\n", with: " | ")
                    print("SMOKE action=editor-fail alert=\(model.alertMessage != nil) fallback=\(model.alertFallbackResult != nil) message=\(message)")
                    exit(0)
                }
                return
            case "editor-args":
                // 驗證指令範本的引號處理：用輔助腳本記錄編輯器實際收到的參數
                let outFile = env["ASTROGREP_SMOKE_OUT"] ?? (NSTemporaryDirectory() + "astrogrep-args.txt")
                let helper = dir + "/editor-helper.sh"
                let quotedOut = "'" + outFile.replacingOccurrences(of: "'", with: "'\\''") + "'"
                try? "#!/bin/sh\nprintf '%s\\n' \"$@\" > \(quotedOut)\n".write(toFile: helper, atomically: true, encoding: .utf8)
                try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper)
                let model = AppModel(state: PersistedState())
                model.state.editorCommand = "\"\(helper)\" -g \"{file}:{line}\""
                let weirdPath = dir + "/it's a test file.txt"
                let result = FileResult(path: weirdPath, fileName: "it's a test file.txt", directory: dir,
                                        size: 1, modified: Date(), matchCount: 1, matchLineNumbers: [42],
                                        lines: [], encodingName: "UTF-8")
                model.openInEditor(result, line: 42)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    let got = (try? String(contentsOfFile: outFile, encoding: .utf8)) ?? "<none>"
                    print("SMOKE action=editor-args alert=\(model.alertMessage != nil) args=\(got.replacingOccurrences(of: "\n", with: " | "))")
                    exit(0)
                }
                return
            case "editor-ok":
                // 指令存在且成功時，不應出現錯誤提示
                let model = AppModel(state: PersistedState())
                model.state.editorCommand = "/usr/bin/true {file}:{line}"
                let result = FileResult(path: dir + "/readme.txt", fileName: "readme.txt", directory: dir,
                                        size: 95, modified: Date(), matchCount: 1, matchLineNumbers: [2],
                                        lines: [], encodingName: "UTF-8")
                model.openInEditor(result, line: 2)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    print("SMOKE action=editor-ok alert=\(model.alertMessage != nil)")
                    exit(0)
                }
                return
            default:
                break
            }
        }

        // 主視窗以外的畫面快照
        if viewName != "main" {
            let model = AppModel(state: PersistedState())
            let size: NSSize
            let root: AnyView
            switch viewName {
            case "exclusions":
                size = NSSize(width: 720, height: 508)
                root = AnyView(ExclusionsView().environmentObject(model))
            case "options":
                size = NSSize(width: 600, height: 480)
                root = AnyView(OptionsView(draft: model.state).environmentObject(model))
            case "about":
                size = NSSize(width: 560, height: 320)
                root = AnyView(AboutView())
            case "print":
                size = NSSize(width: 466, height: 236)
                root = AnyView(PrintDialogView().environmentObject(model))
            case "ruleeditor":
                size = NSSize(width: 380, height: 250)
                root = AnyView(ExclusionEditorView(
                    rule: ExclusionRule(enabled: true, category: .file, type: .size, value: "1 KB", option: .greaterThan),
                    isNew: false, onSave: { _ in }))
            default:
                size = NSSize(width: 640, height: 430)
                root = AnyView(GroupManagerView().environmentObject(model))
            }
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = viewName
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: root)
            window.appearance = NSAppearance(named: .aqua)   // 模擬淺色系統外觀
            window.center()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                let ok = snapshot(window: window, to: outPath)
                print("SMOKE view=\(viewName) snapshot=\(ok ? outPath : "FAILED")")
                exit(0)
            }
            return
        }

        // 主視窗：以真實引擎搜尋後截圖
        var state = PersistedState()
        state.searchPath = dir
        state.pattern = pattern
        state.contextLines = 5
        // 額外的選項旗標（逗號分隔）：namesonly、negation、nobuffer、regex、casesensitive、wholeword
        let flags = Set((env["ASTROGREP_SMOKE_FLAGS"] ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        if flags.contains("namesonly") { state.showFileNamesOnly = true }
        if flags.contains("negation") { state.negation = true }
        if flags.contains("nobuffer") { state.showAllResultsAfterSearch = false }
        if flags.contains("regex") { state.useRegex = true }
        if flags.contains("casesensitive") { state.caseSensitive = true }
        if flags.contains("wholeword") { state.wholeWord = true }
        if flags.contains("nowrap") { state.wrapLongLines = false }
        if flags.contains("nolinenumbers") { state.showLineNumbers = false }
        // 指定結果清單五個固定欄寬：Name,File Extension,Date Modified,Size,Count
        if let columns = env["ASTROGREP_SMOKE_COLUMNS"] {
            let values = columns.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            if values.count == 5 { state.columnWidths = values }
        }
        let model = AppModel(state: state)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 700),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = model.windowTitle
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: MainView().environmentObject(model))
        window.appearance = NSAppearance(named: .aqua)   // 模擬淺色系統外觀
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        model.startSearch()

        Task { @MainActor in
            // 等待搜尋結束（最多 30 秒）
            var waited = 0.0
            while model.isSearching || model.summary == nil {
                try? await Task.sleep(nanoseconds: 100_000_000)
                waited += 0.1
                if waited > 30 { break }
            }
            // 可指定要選取的檔名（方便截圖或測試預覽換行）
            if let select = env["ASTROGREP_SMOKE_SELECT"],
               let target = model.results.first(where: { $0.fileName == select || $0.path.hasSuffix(select) }) {
                model.selectedPath = target.path
            }
            // 等待 SwiftUI 完成重繪
            try? await Task.sleep(nanoseconds: 800_000_000)

            let ok = snapshot(window: window, to: outPath)

            // 同時驗證匯出與列印內容的產生流程
            let options = model.state.makeOptions()
            let base = (outPath as NSString).deletingPathExtension
            let csv = Exporter.data(results: model.results, format: .csv, options: options)
            let html = Exporter.data(results: model.results, format: .html, options: options)
            let text = Exporter.data(results: model.results, format: .text, options: options)
            try? csv.write(to: URL(fileURLWithPath: base + ".csv"))
            try? html.write(to: URL(fileURLWithPath: base + ".html"))
            try? text.write(to: URL(fileURLWithPath: base + ".txt"))
            let printContent = Printer.buildContent(results: model.results, options: options, width: 540)
            let fileListContent = Printer.buildContent(results: model.results, options: options, width: 540, fileListOnly: true)

            let summary = model.summary
            print("SMOKE snapshot=\(ok ? outPath : "FAILED") files=\(summary?.matchedFiles ?? -1) matches=\(summary?.totalMatches ?? -1) scanned=\(summary?.scannedFiles ?? -1) error=\(summary?.errorMessage ?? "none") export=csv:\(csv.count),html:\(html.count),txt:\(text.count) print:\(printContent.length) filelist:\(fileListContent.length)")
            exit(0)
        }
    }

    private static func snapshot(window: NSWindow, to path: String) -> Bool {
        guard let view = window.contentView else { return false }
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return false }
        view.cacheDisplay(in: bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            return true
        } catch {
            return false
        }
    }
}

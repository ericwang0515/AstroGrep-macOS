import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AstroGrepCore

/// 應用程式的中央狀態：搜尋設定、結果、搜尋任務與各種動作
@MainActor
final class AppModel: ObservableObject {
    // MARK: 可保存的設定
    @Published var state: PersistedState {
        didSet {
            if state != oldValue { scheduleSave() }
        }
    }

    // MARK: 搜尋狀態
    @Published private(set) var results: [FileResult] = []
    @Published var selectedPath: String?
    @Published private(set) var isSearching = false
    @Published private(set) var progress = SearchProgress()
    @Published private(set) var summary: SearchSummary?

    // MARK: UI 狀態
    @Published var alertMessage: String?
    /// 編輯器開啟失敗時，記住該檔案以便在提示中提供「Open with Default App」按鈕
    @Published var alertFallbackResult: FileResult?
    @Published var showGroupManager = false
    @Published var showExclusions = false
    @Published var showOptions = false
    @Published var showAbout = false
    @Published var showPrintDialog = false

    private var searchTask: Task<Void, Never>?
    private var searchID = UUID()
    private var saveTask: Task<Void, Never>?
    /// 「Show all results after search」啟用時，先暫存結果，搜尋結束才一起顯示
    private var bufferedResults: [FileResult] = []
    private var buffersResults = false

    /// - Parameter state: 指定初始設定；傳 nil 時從磁碟載入（煙霧測試會傳入自訂狀態，避免讀寫真實設定）
    init(state: PersistedState? = nil) {
        self.state = state ?? PersistedState.load()
    }

    // MARK: - 衍生狀態

    var selectedResult: FileResult? {
        guard let path = selectedPath else { return nil }
        return results.first { $0.path == path }
    }

    var canSearch: Bool {
        !state.pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !state.searchPath.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// 視窗標題：仿原版「<搜尋路徑> - AstroGrep」
    var windowTitle: String {
        let path = state.searchPath.trimmingCharacters(in: .whitespaces)
        if path.isEmpty { return "AstroGrep" }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let display: String
        if path == home {
            display = "~"
        } else if path.hasPrefix(home + "/") {
            display = "~" + path.dropFirst(home.count)
        } else {
            display = path
        }
        return "\(display) - AstroGrep"
    }

    // MARK: - 搜尋

    func startSearch() {
        let options = state.makeOptions()
        guard !options.path.isEmpty else {
            alertMessage = "Please enter a search path."
            return
        }
        guard !options.pattern.isEmpty else {
            alertMessage = "Please enter search text."
            return
        }

        // 取消上一次搜尋，並以新的 id 忽略舊任務的延遲回呼
        searchTask?.cancel()
        let id = UUID()
        searchID = id
        results = []
        selectedPath = nil
        summary = nil
        progress = SearchProgress()
        isSearching = true
        bufferedResults = []
        buffersResults = !state.showAllResultsAfterSearch
        state.recordSearch(path: options.path, pattern: options.pattern)

        let engine = SearchEngine()
        searchTask = Task {
            await self.performSearch(engine: engine, options: options, id: id)
        }
    }

    /// 執行引擎並把結果與進度送回主執行緒（呼叫端會以 id 過濾舊搜尋的延遲回呼）
    private func performSearch(engine: SearchEngine, options: SearchOptions, id: UUID) async {
        let result = await engine.run(options: options, onResult: { file in
            await self.receive(file, id: id)
        }, onProgress: { p in
            await self.receive(p, id: id)
        })
        finish(result, id: id)
    }

    func stopSearch() {
        searchTask?.cancel()
    }

    private func receive(_ file: FileResult, id: UUID) {
        guard id == searchID else { return }
        if buffersResults {
            bufferedResults.append(file)
            return
        }
        results.append(file)
        if selectedPath == nil { selectedPath = file.path }
    }

    private func receive(_ progress: SearchProgress, id: UUID) {
        guard id == searchID else { return }
        self.progress = progress
    }

    private func finish(_ summary: SearchSummary, id: UUID) {
        guard id == searchID else { return }
        // 緩衝模式：搜尋結束後才把所有結果一次顯示
        if buffersResults && summary.errorMessage == nil {
            results = bufferedResults
            bufferedResults = []
            if selectedPath == nil { selectedPath = results.first?.path }
        }
        self.summary = summary
        isSearching = false
        searchTask = nil
        if let error = summary.errorMessage {
            alertMessage = error
        } else if state.promptOnExcludedOrError && (summary.excludedItems + summary.skippedFiles > 0 || summary.unreadableFiles > 0) {
            alertMessage = "The search finished with \(summary.excludedItems + summary.skippedFiles) excluded item(s) and \(summary.unreadableFiles) error(s)."
        }
    }

    func clearResults() {
        results = []
        selectedPath = nil
        summary = nil
        progress = SearchProgress()
    }

    // MARK: - 資料夾與檔案類型群組

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        let expanded = (state.searchPath as NSString).expandingTildeInPath
        if FileManager.default.fileExists(atPath: expanded) {
            panel.directoryURL = URL(fileURLWithPath: expanded, isDirectory: true)
        }
        if panel.runModal() == .OK, let url = panel.url {
            state.searchPath = url.path
        }
    }

    /// 拖放資料夾到路徑欄
    func acceptDroppedFolder(_ url: URL) {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            state.searchPath = url.path
        }
    }

    func selectGroup(_ id: UUID?) {
        state.selectedGroupID = id
        if let id, let group = state.fileTypeGroups.first(where: { $0.id == id }) {
            state.fileTypesText = group.patterns
        }
    }

    func setFileTypesText(_ text: String) {
        state.fileTypesText = text
        state.selectedGroupID = nil
    }

    func addGroup() {
        state.fileTypeGroups.append(FileTypeGroup(name: "New Group", patterns: "*.txt"))
    }

    func deleteGroup(_ id: UUID) {
        state.fileTypeGroups.removeAll { $0.id == id }
        if state.selectedGroupID == id { state.selectedGroupID = nil }
    }

    /// 關閉群組管理視窗時，把目前選取群組的最新樣式同步回類型欄位
    func syncSelectedGroup() {
        guard let id = state.selectedGroupID,
              let group = state.fileTypeGroups.first(where: { $0.id == id }) else { return }
        state.fileTypesText = group.patterns
    }

    func clearRecents() {
        state.recentPaths = []
        state.recentPatterns = []
    }

    // MARK: - 排除規則

    func setExclusionEnabled(_ id: UUID, _ enabled: Bool) {
        guard let index = state.exclusionRules.firstIndex(where: { $0.id == id }) else { return }
        state.exclusionRules[index].enabled = enabled
    }

    /// 點擊 Enabled 標頭：全部啟用／全部停用
    func toggleAllExclusions() {
        let allEnabled = state.exclusionRules.allSatisfy(\.enabled)
        for index in state.exclusionRules.indices {
            state.exclusionRules[index].enabled = !allEnabled
        }
    }

    func addExclusion(_ rule: ExclusionRule) {
        state.exclusionRules.append(rule)
    }

    func updateExclusion(_ rule: ExclusionRule) {
        guard let index = state.exclusionRules.firstIndex(where: { $0.id == rule.id }) else { return }
        state.exclusionRules[index] = rule
    }

    func deleteExclusion(_ id: UUID) {
        state.exclusionRules.removeAll { $0.id == id }
    }

    func restoreDefaultExclusions() {
        state.exclusionRules = ExclusionRule.defaults()
    }

    // MARK: - 結果清單欄寬

    /// 儲存使用者拖曳調整後的欄寬（Name、File Extension、Date Modified、Size、Count）
    func saveColumnWidths(_ widths: [Double]) {
        guard widths.count == 5 else { return }
        let rounded = widths.map { (($0 * 2).rounded() / 2) }   // 以 0.5pt 為單位
        if state.columnWidths != rounded {
            state.columnWidths = rounded
        }
    }

    // MARK: - Options 對話框

    /// 套用 Options 對話框的內容
    func applyOptions(_ newState: PersistedState) {
        var updated = newState
        let limit = max(1, min(updated.maxRecentPaths, 100))
        updated.recentPaths = Array(updated.recentPaths.prefix(limit))
        updated.recentPatterns = Array(updated.recentPatterns.prefix(limit))
        state = updated
    }

    // MARK: - 開啟檔案

    func openWithDefaultApp(_ result: FileResult) {
        if !NSWorkspace.shared.open(URL(fileURLWithPath: result.path)) {
            alertFallbackResult = nil
            alertMessage = "Could not open \"\(result.fileName)\".\nmacOS could not find an application to open this file."
        }
    }

    /// 以編輯器開啟並跳到指定行（編輯器指令留空時改用系統預設程式）
    func openInEditor(_ result: FileResult, line: Int) {
        EditorLauncher.open(result: result, line: line, template: state.editorCommand) { [weak self] message in
            guard let self else { return }
            self.alertFallbackResult = result
            self.alertMessage = message
        }
    }

    /// 開啟目前選取的結果（雙擊、⌘O、右鍵皆走這個流程）
    func openSelectedFile() {
        guard let result = selectedResult else { return }
        openInEditor(result, line: result.matchLineNumbers.first ?? 1)
    }

    func revealInFinder(_ result: FileResult) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: result.path)])
    }

    func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func copyMatchLines(_ result: FileResult) {
        let text = result.lines
            .filter(\.isMatch)
            .map { "\($0.lineNumber): \($0.text)" }
            .joined(separator: "\n")
        copyToClipboard(text)
    }

    // MARK: - 匯出與列印

    func export(format: ExportFormat) {
        guard !results.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "AstroGrep-Results-\(Formatters.timestamp()).\(format.fileExtension)"
        panel.title = "Export Search Results (\(format.displayName))"
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let data = Exporter.data(results: results, format: format, options: state.makeOptions())
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            alertMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    /// 列印（由 Print 對話框呼叫）
    func printResults(mode: PrintMode) {
        guard !results.isEmpty else { return }
        Printer.printResults(results: results, options: state.makeOptions(), mode: mode, selected: selectedResult)
    }

    func pageSetup() {
        Printer.pageSetup()
    }

    // MARK: - 設定保存（變更後延遲寫入，避免每次按鍵都寫檔）

    private func scheduleSave() {
        saveTask?.cancel()
        let snapshot = state
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            snapshot.save()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        state.save()
    }
}

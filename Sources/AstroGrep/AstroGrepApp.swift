import SwiftUI

extension Notification.Name {
    /// 跳到下一個符合（⌘G）
    static let astroNextMatch = Notification.Name("AstroGrep.nextMatch")
    /// 跳到上一個符合（⇧⌘G）
    static let astroPrevMatch = Notification.Name("AstroGrep.prevMatch")
}

/// 應用程式代理：關閉最後一個視窗時結束程式，並支援開發用的煙霧測試模式
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        SmokeTest.runIfRequested()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct AstroGrepApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("AstroGrep") {
            MainView()
                .environmentObject(model)
        }
        .defaultSize(width: 980, height: 700)
        .commands {
            AppCommands(model: model)
        }
    }
}

/// 選單列與快捷鍵（仿原版：File／Edit／View／Tools／Help + 搜尋相關指令）
struct AppCommands: Commands {
    @ObservedObject var model: AppModel

    var body: some Commands {
        // 移除「新增視窗」等與本程式無關的項目
        CommandGroup(replacing: .newItem) { }

        CommandGroup(replacing: .appInfo) {
            Button("About AstroGrep") { model.showAbout = true }
        }
        CommandGroup(replacing: .appSettings) {
            Button("Options…") { model.showOptions = true }
                .keyboardShortcut(",", modifiers: .command)
        }

        CommandMenu("Search") {
            Button("Search") { model.startSearch() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!model.canSearch || model.isSearching)
            Button("Cancel") { model.stopSearch() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!model.isSearching)
            Divider()
            Button("Open Selected File") { model.openSelectedFile() }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(model.selectedResult == nil)
            Button("Next Match") { NotificationCenter.default.post(name: .astroNextMatch, object: nil) }
                .keyboardShortcut("g", modifiers: .command)
                .disabled(model.results.isEmpty)
            Button("Previous Match") { NotificationCenter.default.post(name: .astroPrevMatch, object: nil) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(model.results.isEmpty)
            Divider()
            Button("Exclusions…") { model.showExclusions = true }
            Button("Manage File Types…") { model.showGroupManager = true }
        }

        CommandMenu("View") {
            Toggle("Word Wrap", isOn: Binding(
                get: { model.state.wrapLongLines },
                set: { model.state.wrapLongLines = $0 }
            ))
            .keyboardShortcut("w", modifiers: [.command, .option])
            Toggle("Show Line Numbers", isOn: Binding(
                get: { model.state.showLineNumbers },
                set: { model.state.showLineNumbers = $0 }
            ))
        }

        CommandMenu("Tools") {
            Button("Options…") { model.showOptions = true }
            Button("Exclusions…") { model.showExclusions = true }
            Button("Manage File Types…") { model.showGroupManager = true }
        }

        CommandGroup(replacing: .printItem) {
            Button("Print…") { model.showPrintDialog = true }
                .keyboardShortcut("p", modifiers: .command)
                .disabled(model.results.isEmpty)
        }

        CommandGroup(after: .importExport) {
            Menu("Export Results") {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Button("\(format.displayName)…") { model.export(format: format) }
                }
            }
            .disabled(model.results.isEmpty)
        }
    }
}

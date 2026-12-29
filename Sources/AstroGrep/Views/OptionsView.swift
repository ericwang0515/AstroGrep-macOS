import SwiftUI
import AstroGrepCore

/// Options 對話框（仿原版截圖：上方頁籤、白色內容區、右下 OK／Cancel）
struct OptionsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: PersistedState
    @State private var tab: OptionsTab = .general

    enum OptionsTab: String, CaseIterable {
        case general = "General"
        case fileEncoding = "File Encoding"
        case textEditors = "Text Editors"
        case results = "Results"
        case plugins = "Plugins"
    }

    init(draft: PersistedState) {
        _draft = State(initialValue: draft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            tabStrip

            Group {
                switch tab {
                case .general: generalTab
                case .fileEncoding: encodingTab
                case .textEditors: editorsTab
                case .results: resultsTab
                case .plugins: pluginsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(14)
            .background(Color.white)
            .overlay(Rectangle().stroke(WinTheme.fieldBorder, lineWidth: 1))

            HStack(spacing: 8) {
                Spacer()
                Button("OK") {
                    model.applyOptions(draft)
                    dismiss()
                }
                .buttonStyle(WinButtonStyle(fixedWidth: 74))
                .keyboardShortcut(.defaultAction)
                Button("Cancel") { dismiss() }
                    .buttonStyle(WinButtonStyle(fixedWidth: 74))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 12)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(width: 600, height: 480)
        .background(WinTheme.dialogBackground)
        .winAppearance()
    }

    // MARK: - 頁籤列

    private var tabStrip: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(OptionsTab.allCases, id: \.self) { item in
                let active = item == tab
                Button {
                    tab = item
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 12))
                        .foregroundStyle(WinTheme.label)
                        .lineLimit(1)
                        .padding(.horizontal, 9)
                        .frame(height: 23)
                        .background(active ? Color.white : Color(red: 0.93, green: 0.93, blue: 0.93))
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(active ? WinTheme.fieldBorder : WinTheme.subtleBorder, lineWidth: 1)
                        )
                        .padding(.bottom, active ? 0 : 1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.leading, 2)
    }

    // MARK: - General

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                WinNumberSpinner(value: $draft.maxRecentPaths, range: 1...50)
                Text("Number of most recently used paths to store")
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
            }
            Toggle("Save search options on exit.", isOn: $draft.saveOptionsOnExit)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Show a prompt when a search yields items being excluded or an error occurs.", isOn: $draft.promptOnExcludedOrError)
                .toggleStyle(WinCheckboxToggleStyle())
            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: - File Encoding

    private var encodingTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("Default file encoding:")
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
                Picker("Default file encoding", selection: $draft.encodingID) {
                    ForEach(TextEncodingOption.all) { option in
                        Text(option.name).tag(option.id)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
            }
            Text("Auto Detect checks for a BOM, UTF-8, UTF-16 and common CJK encodings (Big5, GB18030, Shift-JIS, EUC-KR). Files that cannot be decoded are skipped when the \"Is Binary\" exclusion is enabled.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: - Text Editors

    private var editorsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Text editor command:")
                .font(.system(size: 12))
                .foregroundStyle(WinTheme.label)
            TextField("Leave empty to open files with the default application", text: $draft.editorCommand)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
            HStack(spacing: 8) {
                Text("Common editors:")
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
                Menu("Choose an editor…") {
                    ForEach(EditorLauncher.presets, id: \.name) { preset in
                        Button(preset.name) { draft.editorCommand = preset.command }
                    }
                    Divider()
                    Button("Clear (use default application)") { draft.editorCommand = "" }
                }
                .fixedSize()
            }
            Text("Placeholders: {file} = file path, {line} = line number, {dir} = folder. The command runs through the login shell, so tools installed with Homebrew (code, cursor, subl, zed…) are available.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: - Results

    private var resultsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle("Show line numbers in preview", isOn: $draft.showLineNumbers)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Wrap long lines in preview", isOn: $draft.wrapLongLines)
                .toggleStyle(WinCheckboxToggleStyle())
            Spacer()
        }
        .padding(.top, 2)
    }

    // MARK: - Plugins

    private var pluginsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("No plugins are installed.")
                .font(.system(size: 12))
                .foregroundStyle(WinTheme.label)
            Text("PDF, Microsoft Word (.docx), Microsoft Excel (.xlsx) and media tag plugins are planned for a later version.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.top, 2)
    }
}

import SwiftUI
import UniformTypeIdentifiers
import AppKit

/// 左側搜尋面板（仿原版 AstroGrep 版面：兩個橘色標題、下拉輸入框、核取方塊、Context Lines、Exclusions 連結）
struct SearchPanelView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                WinSectionHeader(title: "AstroGrep Search")
                    .padding(.bottom, 12)

                VStack(alignment: .leading, spacing: 0) {
                    fieldLabel("Search Path")
                    searchPathRow

                    fieldLabel("File Types").padding(.top, 10)
                    fileTypesCombo

                    fieldLabel("Search Text").padding(.top, 10)
                    searchTextCombo

                    buttonsRow.padding(.top, 12)

                    WinSectionHeader(title: "Search Options")
                        .padding(.top, 10)
                        .padding(.bottom, 10)

                    optionsList

                    Button("Exclusions") { model.showExclusions = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(WinTheme.link)
                        .underline()
                        .padding(.top, 12)
                        .help("Edit file and directory exclusions")
                }
                .padding(.leading, 14)
            }
            .padding(.leading, 14)
            .padding(.trailing, 26)
            .padding(.top, 7)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.white)
    }

    // MARK: - 欄位標籤

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12))
            .foregroundStyle(WinTheme.label)
            .padding(.bottom, 4)
    }

    // MARK: - Search Path

    private var searchPathRow: some View {
        HStack(spacing: 6) {
            WinCombo {
                TextField("Search Path", text: $model.state.searchPath)
                    .onSubmit { model.startSearch() }
                    .onDrop(of: [UTType.fileURL], isTargeted: nil) { providers in
                        handleDrop(providers)
                    }
            } menu: {
                recentItems(model.state.recentPaths, emptyText: "No recent paths") {
                    model.state.searchPath = $0
                }
            }
            Button {
                model.chooseFolder()
            } label: {
                ZStack {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Color(red: 0.93, green: 0.72, blue: 0.27))
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(Color(red: 0.35, green: 0.25, blue: 0.05))
                        .offset(x: 4, y: 3)
                }
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Browse for a search folder")
        }
    }

    // MARK: - File Types

    private var fileTypesCombo: some View {
        WinCombo {
            TextField("File Types", text: Binding(
                get: { model.state.fileTypesText },
                set: { model.setFileTypesText($0) }
            ))
            .onSubmit { model.startSearch() }
            .help("Restrict the search to certain file types, separated by ; or , (e.g. *.swift;*.md). *.* matches all files.")
        } menu: {
            ForEach(model.state.fileTypeGroups) { group in
                Button(group.name) { model.selectGroup(group.id) }
            }
            Divider()
            Button("Manage File Types…") { model.showGroupManager = true }
        }
    }

    // MARK: - Search Text

    private var searchTextCombo: some View {
        WinCombo {
            TextField("Search Text", text: $model.state.pattern)
                .onSubmit { model.startSearch() }
        } menu: {
            recentItems(model.state.recentPatterns, emptyText: "No recent search text") {
                model.state.pattern = $0
            }
        }
    }

    // MARK: - 按鈕列

    private var buttonsRow: some View {
        HStack(spacing: 0) {
            // Search 分裂按鈕：主按鈕 + 下拉選單
            HStack(spacing: 1) {
                Button("Search") { model.startSearch() }
                    .buttonStyle(WinButtonStyle(fixedWidth: 74))
                    .disabled(model.isSearching)
                // 下拉箭頭與 Search 按鈕同高（24pt）；外層 frame 固定大小，避免 Menu 的內建高度讓兩者不一致
                WinArrowMenu(width: 20, height: 24) {
                    Button("Clear Results") { model.clearResults() }
                    Divider()
                    Button("Clear Recent Paths and Search Text") { model.clearRecents() }
                }
                .disabled(model.isSearching)
                .frame(width: 20, height: 24, alignment: .center)
                .background(
                    LinearGradient(colors: [WinTheme.buttonTop, WinTheme.buttonBottom], startPoint: .top, endPoint: .bottom)
                )
                .overlay(RoundedRectangle(cornerRadius: 2).stroke(WinTheme.buttonBorder, lineWidth: 1))
                .opacity(model.isSearching ? 0.5 : 1)
            }
            Spacer(minLength: 16)
            Button("Cancel") { model.stopSearch() }
                .buttonStyle(WinButtonStyle(fixedWidth: 80))
                .disabled(!model.isSearching)
        }
    }

    // MARK: - Search Options

    private var optionsList: some View {
        VStack(alignment: .leading, spacing: 7) {
            Toggle("Regular Expressions", isOn: $model.state.useRegex)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Case Sensitive", isOn: $model.state.caseSensitive)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Whole Word", isOn: $model.state.wholeWord)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Search Subfolders", isOn: $model.state.recursive)
                .toggleStyle(WinCheckboxToggleStyle())
            Toggle("Show File Names Only", isOn: $model.state.showFileNamesOnly)
                .toggleStyle(WinCheckboxToggleStyle())
                .help("Show only the names of files that contain the search text; file contents are not displayed.")
            Toggle("Negation", isOn: $model.state.negation)
                .toggleStyle(WinCheckboxToggleStyle())
                .help("List files that do not contain the search text.")
            Toggle("Show all results after search", isOn: $model.state.showAllResultsAfterSearch)
                .toggleStyle(WinCheckboxToggleStyle())
                .help("Wait until the search finishes, then show all results at once.")
            HStack(spacing: 8) {
                WinNumberSpinner(value: $model.state.contextLines, range: 0...50)
                Text("Context Lines")
                    .font(.system(size: 13))
                    .foregroundStyle(WinTheme.label)
            }
            .padding(.top, 2)
            .help("Number of lines surrounding each match to display in the preview.")
        }
    }

    // MARK: - 最近使用選單內容

    @ViewBuilder
    private func recentItems(_ items: [String], emptyText: String, pick: @escaping (String) -> Void) -> some View {
        if items.isEmpty {
            Text(emptyText)
        } else {
            ForEach(items, id: \.self) { item in
                Button(item) { pick(item) }
            }
            Divider()
            Button("Clear Recent List") { model.clearRecents() }
        }
    }

    // MARK: - 拖放資料夾

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
            guard let data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in
                model.acceptDroppedFolder(url)
            }
        }
        return true
    }
}

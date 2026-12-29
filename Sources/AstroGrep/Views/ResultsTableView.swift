import SwiftUI
import AppKit
import AstroGrepCore

/// 搜尋結果清單（仿原版 AstroGrep / Windows Details 檢視：Name、Located In、File Extension、Date Modified、Size、Count）
struct ResultsTableView: View {
    @EnvironmentObject private var model: AppModel

    @State private var sortColumn: SortColumn = .name
    @State private var ascending = true

    private enum SortColumn: String, CaseIterable {
        case name = "Name"
        case locatedIn = "Located In"
        case fileExtension = "File Extension"
        case dateModified = "Date Modified"
        case size = "Size"
        case count = "Count"
    }

    // 欄位寬度（Located In 佔用剩餘空間）
    private let nameWidth: CGFloat = 138
    private let extensionWidth: CGFloat = 92
    private let dateWidth: CGFloat = 142
    private let sizeWidth: CGFloat = 86
    private let countWidth: CGFloat = 56

    private var sortedResults: [FileResult] {
        let list = model.results
        func compare<T: Comparable>(_ keyPath: KeyPath<FileResult, T>) -> [FileResult] {
            list.sorted { a, b in
                let x = a[keyPath: keyPath]
                let y = b[keyPath: keyPath]
                if x == y { return a.fileName.localizedStandardCompare(b.fileName) == .orderedAscending }
                return ascending ? x < y : x > y
            }
        }
        switch sortColumn {
        case .name:
            return list.sorted { a, b in
                let order = a.fileName.localizedStandardCompare(b.fileName)
                if order == .orderedSame {
                    return a.directory.localizedStandardCompare(b.directory) == .orderedAscending
                }
                return ascending ? order == .orderedAscending : order == .orderedDescending
            }
        case .locatedIn:
            return list.sorted { a, b in
                let order = a.directory.localizedStandardCompare(b.directory)
                if order == .orderedSame { return a.fileName.localizedStandardCompare(b.fileName) == .orderedAscending }
                return ascending ? order == .orderedAscending : order == .orderedDescending
            }
        case .fileExtension: return compare(\.fileExtension)
        case .dateModified: return compare(\.modified)
        case .size: return compare(\.size)
        case .count: return compare(\.matchCount)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerRow
            Rectangle()
                .fill(WinTheme.subtleBorder)
                .frame(height: 1)
            if model.results.isEmpty {
                emptyArea
            } else {
                listArea
            }
        }
        .background(Color.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 標頭列

    private var headerRow: some View {
        HStack(spacing: 0) {
            headerCell("Name", column: .name, width: nameWidth, separator: false)
            headerCell("Located In", column: .locatedIn, width: nil, separator: true)
            headerCell("File Extension", column: .fileExtension, width: extensionWidth, separator: true)
            headerCell("Date Modified", column: .dateModified, width: dateWidth, separator: true)
            headerCell("Size", column: .size, width: sizeWidth, separator: true)
            headerCell("Count", column: .count, width: countWidth, separator: true)
        }
        .frame(height: 22)
        .background(Color(red: 0.992, green: 0.992, blue: 0.992))
    }

    @ViewBuilder
    private func headerCell(_ title: String, column: SortColumn, width: CGFloat?, separator: Bool) -> some View {
        let button = Button {
            if sortColumn == column {
                ascending.toggle()
            } else {
                sortColumn = column
                ascending = true
            }
        } label: {
            HStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
                    .lineLimit(1)
                if sortColumn == column {
                    Image(systemName: ascending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundStyle(WinTheme.disabledText)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, separator ? 6 : 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if let width {
            button
                .frame(width: width, alignment: .leading)
                .overlay(alignment: .leading) {
                    if separator {
                        Rectangle().fill(WinTheme.headerSeparator).frame(width: 1)
                    }
                }
        } else {
            button
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if separator {
                        Rectangle().fill(WinTheme.headerSeparator).frame(width: 1)
                    }
                }
        }
    }

    // MARK: - 清單

    private var listArea: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(sortedResults) { result in
                    row(for: result)
                }
            }
        }
        .background(Color.white)
    }

    private func row(for result: FileResult) -> some View {
        let isSelected = model.selectedPath == result.path
        let textColor = isSelected ? Color.white : WinTheme.label
        return HStack(spacing: 0) {
            HStack(spacing: 4) {
                FileTypeIcon(ext: result.fileExtension)
                Text(result.fileName)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.leading, 5)
            .frame(width: nameWidth, alignment: .leading)

            Text(result.directory)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.leading, 6)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(result.fileExtension)
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: extensionWidth, alignment: .leading)

            Text(Formatters.winDate(result.modified))
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: dateWidth, alignment: .leading)

            Text(Formatters.winByteCount(result.size))
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: sizeWidth, alignment: .leading)

            Text(verbatim: "\(result.matchCount)")
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: countWidth, alignment: .leading)
        }
        .font(.system(size: 12))
        .foregroundStyle(textColor)
        .frame(height: 19)
        .background(isSelected ? WinTheme.selection : Color.clear)
        .contentShape(Rectangle())
        .help(result.path)
        // 單擊選取、雙擊開啟：用 simultaneousGesture 才能與單擊手勢並存，
        // 否則單擊會先被辨識，雙擊永遠不會觸發。
        .onTapGesture {
            model.selectedPath = result.path
        }
        .simultaneousGesture(
            TapGesture(count: 2).onEnded {
                model.openInEditor(result, line: result.matchLineNumbers.first ?? 1)
            }
        )
        .contextMenu {
            Button("Open with Default Program") {
                model.openWithDefaultApp(result)
            }
            Button {
                model.openInEditor(result, line: result.matchLineNumbers.first ?? 1)
            } label: {
                Text(verbatim: "Open in Editor (Line \(result.matchLineNumbers.first ?? 1))")
            }
            Divider()
            Button("Show in Finder") {
                model.revealInFinder(result)
            }
            Button("Copy Path") {
                model.copyToClipboard(result.path)
            }
            Button("Copy Matching Lines") {
                model.copyMatchLines(result)
            }
            Divider()
            Menu("Export Results") {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Button("\(format.displayName)…") { model.export(format: format) }
                }
            }
        }
    }

    // MARK: - 空狀態

    private var emptyArea: some View {
        VStack {
            Spacer()
            if !model.isSearching {
                Text(emptyHint)
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.disabledText)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }

    private var emptyHint: String {
        if model.summary?.errorMessage != nil { return "" }
        if model.summary != nil { return "No results found." }
        return "Enter a search path and search text, then click Search."
    }
}

// MARK: - 依副檔名顯示的小圖示

struct FileTypeIcon: View {
    let ext: String

    var body: some View {
        icon.frame(width: 16, height: 16)
    }

    @ViewBuilder
    private var icon: some View {
        switch ext {
        case "html", "htm":
            Image(systemName: "globe")
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.16, green: 0.48, blue: 0.78))
        case "xml", "svg":
            badge("chevron.left.forwardslash.chevron.right", color: Color(red: 0.94, green: 0.55, blue: 0.11))
        case "swift":
            Image(systemName: "swift")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(red: 0.94, green: 0.35, blue: 0.14))
        case "json", "yml", "yaml", "toml", "ini", "plist", "cfg", "conf":
            badge("curlybraces", color: Color(red: 0.47, green: 0.36, blue: 0.72))
        case "js", "jsx", "ts", "tsx", "py", "rb", "php", "java", "kt", "go", "rs", "c", "cpp", "h", "hpp", "cs", "m", "mm", "sh", "zsh", "sql", "lua", "dart", "vue", "svelte", "scss", "css", "sas":
            badge("chevron.left.forwardslash.chevron.right", color: Color(red: 0.25, green: 0.55, blue: 0.78))
        case "md", "txt", "rst", "log":
            Image(systemName: "doc.text.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.50, green: 0.60, blue: 0.72))
        case "doc", "docx", "rtf", "odt":
            Image(systemName: "doc.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.16, green: 0.40, blue: 0.78))
        case "xls", "xlsx", "csv", "tsv", "numbers":
            Image(systemName: "tablecells.fill")
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.30))
        case "ppt", "pptx", "key":
            Image(systemName: "rectangle.on.rectangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 0.85, green: 0.40, blue: 0.12))
        case "pdf":
            Image(systemName: "doc.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.82, green: 0.18, blue: 0.18))
        case "png", "jpg", "jpeg", "gif", "bmp", "webp", "heic", "tiff", "ico":
            Image(systemName: "photo.fill")
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.20, green: 0.58, blue: 0.62))
        case "zip", "rar", "7z", "gz", "tar", "bz2", "xz":
            Image(systemName: "archivebox.fill")
                .font(.system(size: 12))
                .foregroundStyle(Color(red: 0.62, green: 0.47, blue: 0.28))
        default:
            Image(systemName: "doc.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.58, green: 0.68, blue: 0.80))
        }
    }

    private func badge(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 8, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 15, height: 15)
            .background(RoundedRectangle(cornerRadius: 2.5).fill(color))
    }
}

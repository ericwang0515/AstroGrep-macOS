import SwiftUI
import AppKit
import AstroGrepCore

/// 搜尋結果清單（仿原版 AstroGrep / Windows Details 檢視：Name、Located In、File Extension、Date Modified、Size、Count）
/// 欄位標題右緣可左右拖曳調整欄寬（會記住；雙擊分隔線可重設該欄寬度），Located In 會自動吸收剩餘空間。
struct ResultsTableView: View {
    @EnvironmentObject private var model: AppModel

    @State private var sortColumn: SortColumn = .name
    @State private var ascending = true
    @State private var dragState: DragState?

    private enum SortColumn: String, CaseIterable {
        case name = "Name"
        case locatedIn = "Located In"
        case fileExtension = "File Extension"
        case dateModified = "Date Modified"
        case size = "Size"
        case count = "Count"
    }

    /// 欄位順序（同時也是分隔線左側欄位的索引）
    private enum Column: Int {
        case name = 0
        case locatedIn = 1
        case fileExtension = 2
        case dateModified = 3
        case size = 4
        case count = 5
    }

    /// 固定五欄的實際寬度：Name、File Extension、Date Modified、Size、Count（Located In 另計）
    private static let minFixed: [CGFloat] = [70, 50, 100, 55, 40]
    private static let minLocatedIn: CGFloat = 60

    /// 版面計算後的各欄寬度
    private struct ColumnLayout {
        var fixed: [CGFloat]
        var locatedIn: CGFloat

        func width(_ column: Column) -> CGFloat {
            switch column {
            case .name: return fixed[0]
            case .locatedIn: return locatedIn
            case .fileExtension: return fixed[1]
            case .dateModified: return fixed[2]
            case .size: return fixed[3]
            case .count: return fixed[4]
            }
        }
    }

    /// 拖曳中的狀態：開始時的寬度、目前寬度與正在拖的分隔線
    private struct DragState {
        let boundary: Int
        let base: [CGFloat]
        var current: [CGFloat]
    }

    // MARK: - 排序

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

    // MARK: - 欄寬計算

    /// 設定檔中的五個固定欄寬（Name、File Extension、Date Modified、Size、Count）
    private var stateFixedWidths: [CGFloat] {
        let stored = model.state.columnWidths
        let values = stored.count == 5 ? stored : PersistedState.defaultColumnWidths
        return values.map { CGFloat($0) }
    }

    private func resolvedLayout(available: CGFloat) -> ColumnLayout {
        Self.resolve(fixed: dragState?.current ?? stateFixedWidths, available: available)
    }

    /// 夾限最小寬度後，由 Located In 吸收剩餘空間；寬度不足時固定欄按比例收斂，避免內容被裁切
    private static func resolve(fixed: [CGFloat], available: CGFloat) -> ColumnLayout {
        var f = zip(fixed, minFixed).map { max($0, $1) }
        let maxSum = max(available - minLocatedIn, 0)
        let sum = f.reduce(0, +)
        if sum > maxSum, sum > 0 {
            let scale = maxSum / sum
            f = f.map { $0 * scale }
        }
        return ColumnLayout(fixed: f, locatedIn: max(available - f.reduce(0, +), 0))
    }

    /// 拖曳分隔線時調整固定欄寬。`boundary` 是分隔線左側欄位的索引：
    /// 0 Name｜Located In、1 Located In｜File Extension、2 Extension｜Date、3 Date｜Size、4 Size｜Count、5 Count 最右緣
    private static func applyDrag(boundary: Int, delta: CGFloat, fixed: [CGFloat], available: CGFloat) -> [CGFloat] {
        var f = fixed
        let maxSum = max(available - minLocatedIn, 0)
        func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
            min(max(value, lower), max(upper, lower))
        }
        switch boundary {
        case 0: // 調整 Name，Located In 吸收
            let others = f[1...4].reduce(0, +)
            f[0] = clamp(f[0] + delta, minFixed[0], maxSum - others)
        case 1: // 調整 File Extension（往右拖會縮小它、Located In 變寬）
            let others = f[0] + f[2] + f[3] + f[4]
            f[1] = clamp(f[1] - delta, minFixed[1], maxSum - others)
        case 2, 3, 4: // 相鄰兩欄一增一減
            let left = boundary - 1   // 2→1(Ext)、3→2(Date)、4→3(Size)
            let pair = f[left] + f[left + 1]
            let newLeft = clamp(f[left] + delta, minFixed[left], pair - minFixed[left + 1])
            f[left] = newLeft
            f[left + 1] = pair - newLeft
        case 5: // 調整 Count，Located In 吸收
            let others = f[0...3].reduce(0, +)
            f[4] = clamp(f[4] + delta, minFixed[4], maxSum - others)
        default:
            break
        }
        return f
    }

    private func updateDrag(boundary: Int, translation: CGFloat, available: CGFloat) {
        if dragState == nil || dragState?.boundary != boundary {
            // 以目前畫面上的寬度為基準，避免拖曳開始時跳動
            let base = resolvedLayout(available: available).fixed
            dragState = DragState(boundary: boundary, base: base, current: base)
        }
        guard let state = dragState else { return }
        let updated = Self.applyDrag(boundary: boundary, delta: translation, fixed: state.base, available: available)
        dragState = DragState(boundary: boundary, base: state.base, current: updated)
    }

    private func endDrag() {
        if let state = dragState {
            model.saveColumnWidths(state.current.map { Double($0) })
        }
        dragState = nil
    }

    /// 雙擊分隔線：把相鄰欄位重設為預設寬度
    private func resetColumns(boundary: Int) {
        let defaults = PersistedState.defaultColumnWidths.map { CGFloat($0) }
        var f = stateFixedWidths
        let indices: [Int]
        switch boundary {
        case 0: indices = [0]
        case 1: indices = [1]
        case 2: indices = [1, 2]
        case 3: indices = [2, 3]
        case 4: indices = [3, 4]
        case 5: indices = [4]
        default: indices = []
        }
        for i in indices { f[i] = defaults[i] }
        model.saveColumnWidths(f.map { Double($0) })
    }

    // MARK: - 內容

    var body: some View {
        GeometryReader { geo in
            let available = max(geo.size.width, 240)
            let layout = resolvedLayout(available: available)
            VStack(spacing: 0) {
                headerRow(layout: layout, available: available)
                Rectangle()
                    .fill(WinTheme.subtleBorder)
                    .frame(height: 1)
                if model.results.isEmpty {
                    emptyArea
                } else {
                    listArea(layout: layout)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .background(Color.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
    }

    // MARK: - 標頭列

    private func headerRow(layout: ColumnLayout, available: CGFloat) -> some View {
        HStack(spacing: 0) {
            headerCell("Name", column: .name, width: layout.width(.name), separator: false, boundary: 0, available: available)
            headerCell("Located In", column: .locatedIn, width: layout.width(.locatedIn), separator: true, boundary: 1, available: available)
            headerCell("File Extension", column: .fileExtension, width: layout.width(.fileExtension), separator: true, boundary: 2, available: available)
            headerCell("Date Modified", column: .dateModified, width: layout.width(.dateModified), separator: true, boundary: 3, available: available)
            headerCell("Size", column: .size, width: layout.width(.size), separator: true, boundary: 4, available: available)
            headerCell("Count", column: .count, width: layout.width(.count), separator: true, boundary: 5, available: available)
        }
        .frame(width: available, height: 22, alignment: .leading)
        .background(Color(red: 0.992, green: 0.992, blue: 0.992))
    }

    private func headerCell(_ title: String, column: SortColumn, width: CGFloat, separator: Bool, boundary: Int, available: CGFloat) -> some View {
        Button {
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
            .padding(.trailing, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: width, alignment: .leading)
        .overlay(alignment: .leading) {
            if separator {
                Rectangle().fill(WinTheme.headerSeparator).frame(width: 1)
            }
        }
        // 欄位右緣的拖曳區：調整此欄與右側欄位的寬度
        .overlay(alignment: .trailing) {
            ColumnResizer(
                onDragChanged: { translation in
                    updateDrag(boundary: boundary, translation: translation, available: available)
                },
                onDragEnded: { endDrag() },
                onReset: { resetColumns(boundary: boundary) }
            )
        }
    }

    // MARK: - 清單

    private func listArea(layout: ColumnLayout) -> some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(sortedResults) { result in
                    row(for: result, layout: layout)
                }
            }
        }
        .background(Color.white)
    }

    private func row(for result: FileResult, layout: ColumnLayout) -> some View {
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
            .frame(width: layout.width(.name), alignment: .leading)

            Text(result.directory)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.leading, 6)
                .padding(.trailing, 4)
                .frame(width: layout.width(.locatedIn), alignment: .leading)

            Text(result.fileExtension)
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: layout.width(.fileExtension), alignment: .leading)

            Text(Formatters.winDate(result.modified))
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: layout.width(.dateModified), alignment: .leading)

            Text(Formatters.winByteCount(result.size))
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: layout.width(.size), alignment: .leading)

            Text(verbatim: "\(result.matchCount)")
                .lineLimit(1)
                .padding(.leading, 6)
                .frame(width: layout.width(.count), alignment: .leading)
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

// MARK: - 欄寬拖曳區

/// 標頭欄位右緣的透明拖曳區：左右拖曳調整欄寬、雙擊重設、游標顯示左右調整箭頭
private struct ColumnResizer: View {
    let onDragChanged: (CGFloat) -> Void
    let onDragEnded: () -> Void
    let onReset: () -> Void

    @State private var hovering = false

    var body: some View {
        Rectangle()
            .fill(Color.clear)
            .frame(width: 8)
            .overlay(alignment: .trailing) {
                // 滑鼠移上去時顯示一條細線，提示這裡可以拖曳
                Rectangle()
                    .fill(hovering ? Color(red: 0.28, green: 0.52, blue: 0.85) : Color.clear)
                    .frame(width: 1, height: 16)
                    .padding(.trailing, 2)
            }
            .contentShape(Rectangle())
            .onHover { inside in
                hovering = inside
                if inside {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if hovering {
                    NSCursor.pop()
                    hovering = false
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        onDragChanged(value.translation.width)
                    }
                    .onEnded { _ in
                        onDragEnded()
                    }
            )
            .simultaneousGesture(
                TapGesture(count: 2).onEnded {
                    onReset()
                }
            )
            .help("Drag to resize the column; double-click to reset")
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

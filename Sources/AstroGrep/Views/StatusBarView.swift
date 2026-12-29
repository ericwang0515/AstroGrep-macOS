import SwiftUI
import AstroGrepCore

/// 底部狀態列（倣原版：左側狀態文字、右側 Total／File／Exclusions／Error 統計格）
struct StatusBarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            Text(statusText)
                .font(.system(size: 12))
                .foregroundStyle(WinTheme.label)
                .lineLimit(1)
                .padding(.leading, 10)
            Spacer(minLength: 8)
            cell("Total", total, background: nil)
            separator
            cell("File", files, background: nil)
            separator
            cell("Exclusions", exclusions, background: exclusions > 0 ? WinTheme.exclusionsYellow : nil)
            separator
            cell("Error", errors, background: errors > 0 ? WinTheme.errorRed : nil)
        }
        .frame(height: 26)
        .background(WinTheme.statusBackground)
    }

    private var separator: some View {
        Rectangle()
            .fill(WinTheme.statusSeparator)
            .frame(width: 1, height: 18)
    }

    private func cell(_ label: String, _ value: Int, background: Color?) -> some View {
        // Text(verbatim:) 避免數字被加上千分位逗號（1234 → "1,234"）
        Text(verbatim: "\(label): \(value)")
            .font(.system(size: 12))
            .monospacedDigit()
            .foregroundStyle(WinTheme.label)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
            .background(background ?? Color.clear)
    }

    // MARK: - 數值

    private var total: Int {
        model.isSearching ? model.progress.scanned : (model.summary?.scannedFiles ?? 0)
    }

    private var files: Int {
        model.isSearching ? model.progress.matchedFiles : (model.summary?.matchedFiles ?? 0)
    }

    private var exclusions: Int {
        guard let summary = model.summary else { return 0 }
        return summary.excludedItems + summary.skippedFiles
    }

    private var errors: Int {
        model.summary?.unreadableFiles ?? 0
    }

    private var statusText: String {
        if model.isSearching { return "Searching..." }
        guard let summary = model.summary else { return "Ready" }
        if summary.errorMessage != nil { return "Search Failed" }
        if summary.cancelled { return "Search Cancelled" }
        return "Search Finished"
    }
}

import Foundation

/// 顯示用的格式化工具（仿 Windows 格式）
enum Formatters {
    /// 仿 Windows 檔案大小：「467 bytes」、「41.5 KB」、「1.2 MB」
    static func winByteCount(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) bytes" }
        let kb = Double(bytes) / 1024
        if kb < 1024 { return trimmed(kb) + " KB" }
        let mb = kb / 1024
        if mb < 1024 { return trimmed(mb) + " MB" }
        let gb = mb / 1024
        return trimmed(gb) + " GB"
    }

    private static func trimmed(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() { return String(format: "%.0f", rounded) }
        return String(format: "%.1f", rounded)
    }

    private static let winDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "M/d/yyyy h:mm:ss a"
        return f
    }()

    /// 仿 Windows：「3/5/2015 3:23:46 PM」
    static func winDate(_ date: Date) -> String {
        winDateFormatter.string(from: date)
    }

    private static let fileStampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f
    }()

    static func timestamp(_ date: Date = Date()) -> String {
        fileStampFormatter.string(from: date)
    }
}

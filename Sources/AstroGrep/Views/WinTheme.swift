import SwiftUI

/// 仿原版 AstroGrep（Windows 經典外觀）的配色
enum WinTheme {
    /// #FE9300：區塊標題與底線
    static let orange = Color(red: 254 / 255, green: 147 / 255, blue: 0)
    /// #FFA900：預覽符合文字的高亮底色
    static let highlight = Color(red: 255 / 255, green: 169 / 255, blue: 0)

    static let label = Color(red: 0.08, green: 0.08, blue: 0.08)
    static let fieldBorder = Color(red: 0.52, green: 0.52, blue: 0.52)
    static let subtleBorder = Color(red: 0.80, green: 0.80, blue: 0.80)
    static let divider = Color(red: 0.86, green: 0.86, blue: 0.86)
    static let headerSeparator = Color(red: 0.88, green: 0.88, blue: 0.88)
    static let contextText = Color(red: 0.70, green: 0.70, blue: 0.70)
    static let lineNumber = Color(red: 0.72, green: 0.72, blue: 0.72)
    static let disabledText = Color(red: 0.62, green: 0.62, blue: 0.62)

    static let buttonTop = Color(red: 0.97, green: 0.97, blue: 0.97)
    static let buttonBottom = Color(red: 0.89, green: 0.89, blue: 0.89)
    static let buttonBorder = Color(red: 0.67, green: 0.67, blue: 0.67)
    static let buttonDisabledBackground = Color(red: 0.95, green: 0.95, blue: 0.95)

    static let statusBackground = Color(red: 0.953, green: 0.953, blue: 0.953)
    static let statusSeparator = Color(red: 0.82, green: 0.82, blue: 0.82)
    static let exclusionsYellow = Color(red: 1.0, green: 0.984, blue: 0.0)
    static let errorRed = Color(red: 1.0, green: 0.80, blue: 0.80)

    /// Windows 選取列藍色
    static let selection = Color(red: 0.0, green: 0.47, blue: 0.84)
    /// 清單中較淡的選取底色
    static let listSelection = Color(red: 0.80, green: 0.91, blue: 1.0)
    /// 對話框底色 #F0F0F0
    static let dialogBackground = Color(red: 0.941, green: 0.941, blue: 0.941)
    static let link = Color(red: 0.02, green: 0.18, blue: 0.72)
}

extension View {
    /// 固定在淺色外觀（仿原版截圖；即使系統為深色模式也維持相同樣貌）
    func winAppearance() -> some View {
        self.environment(\.colorScheme, .light).preferredColorScheme(.light)
    }
}

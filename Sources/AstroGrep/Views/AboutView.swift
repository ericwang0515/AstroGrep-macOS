import SwiftUI
import AppKit

/// About 視窗（仿原版截圖：橘色圓形望遠鏡標誌、斜體襯線標題、版權文字與連結）
struct AboutView: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 18) {
                // 橘色圓形標誌
                ZStack {
                    Circle()
                        .fill(WinTheme.orange)
                    Image(systemName: "binoculars.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(.white)
                }
                .frame(width: 104, height: 104)

                VStack(alignment: .leading, spacing: 8) {
                    Text("AstroGrep")
                        .font(.system(size: 27, design: .serif))
                        .italic()
                        .foregroundStyle(Color.black)
                    Text("Version 0.1.0 (macOS)")
                        .font(.system(size: 11))
                        .foregroundStyle(WinTheme.label)
                    Text("A native macOS reimplementation of AstroGrep 4.4.9.")
                        .font(.system(size: 11))
                        .foregroundStyle(WinTheme.label)
                    Text("Original AstroGrep Copyright (C) 2002 - 2015 AstroComma Inc. and contributors. This is free software distributed under the GNU General Public License v3.")
                        .font(.system(size: 11))
                        .foregroundStyle(WinTheme.label)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white)

            Rectangle().fill(WinTheme.subtleBorder).frame(height: 1)

            VStack(alignment: .leading, spacing: 5) {
                Text("Created by Theodore Ward and converted to .NET by Curtis Beard")
                    .font(.system(size: 11))
                    .foregroundStyle(WinTheme.label)
                // macOS 復刻者署名（只放 email，可點擊開啟郵件程式）
                HStack(spacing: 4) {
                    Text("macOS reimplementation by")
                        .font(.system(size: 11))
                        .foregroundStyle(WinTheme.label)
                    linkButton("ericwang0515@gmail.com", url: "mailto:ericwang0515@gmail.com")
                }
                HStack(spacing: 0) {
                    linkButton("AstroGrep Home Page", url: "https://astrogrep.sourceforge.net/")
                    Spacer()
                    linkButton("GNU License", url: "https://www.gnu.org/licenses/gpl-3.0.html")
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WinTheme.dialogBackground)
        }
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
        .winAppearance()
    }

    private func linkButton(_ title: String, url: String) -> some View {
        Button(title) {
            if let url = URL(string: url) { NSWorkspace.shared.open(url) }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11))
        .foregroundStyle(WinTheme.link)
        .underline()
    }
}

import SwiftUI

/// 列印輸出類型
enum PrintMode: String, CaseIterable, Identifiable {
    case all = "All"
    case selected = "Selected Items"
    case fileList = "File List"

    var id: String { rawValue }
}

/// Print 對話框（仿原版截圖：選擇輸出類型清單 + Print／Page Setup／Cancel）
struct PrintDialogView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var mode: PrintMode = .all

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Print")
                .font(.system(size: 13))
                .foregroundStyle(WinTheme.label)
                .frame(maxWidth: .infinity, alignment: .center)

            Text("Please select the output type:")
                .font(.system(size: 12))
                .foregroundStyle(WinTheme.label)

            VStack(spacing: 0) {
                ForEach(PrintMode.allCases) { item in
                    let enabled = item != .selected || model.selectedResult != nil
                    Button {
                        mode = item
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 12))
                            .foregroundStyle(enabled ? WinTheme.label : WinTheme.disabledText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .frame(height: 18)
                            .background(mode == item ? WinTheme.listSelection : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 1)
                                    .stroke(mode == item ? Color(red: 0.55, green: 0.75, blue: 0.95) : Color.clear, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!enabled)
                }
                Spacer(minLength: 0)
            }
            .padding(2)
            .frame(height: 84)
            .background(Color.white)
            .overlay(Rectangle().stroke(WinTheme.fieldBorder, lineWidth: 1))

            HStack(spacing: 8) {
                Button("Print") {
                    let selectedMode = mode
                    dismiss()
                    // 等 sheet 收合後再開啟系統列印面板
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        model.printResults(mode: selectedMode)
                    }
                }
                .buttonStyle(WinButtonStyle(fixedWidth: 92))
                .keyboardShortcut(.defaultAction)

                Button("Page Setup") {
                    model.pageSetup()
                }
                .buttonStyle(WinButtonStyle(fixedWidth: 96))

                Spacer()

                Button("Cancel") { dismiss() }
                    .buttonStyle(WinButtonStyle(fixedWidth: 84))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(width: 466)
        .background(WinTheme.dialogBackground)
        .winAppearance()
    }
}

import SwiftUI

// MARK: - 核取方塊（倣 Windows 樣式）

struct WinCheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color.white)
                    RoundedRectangle(cornerRadius: 1.5)
                        .stroke(Color(red: 0.36, green: 0.36, blue: 0.36), lineWidth: 1)
                    if configuration.isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color.black)
                    }
                }
                .frame(width: 13, height: 13)
                configuration.label
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 按鈕（倣 Windows 經典按鈕）

struct WinButtonStyle: ButtonStyle {
    var fixedWidth: CGFloat? = nil

    func makeBody(configuration: Configuration) -> some View {
        WinButtonBody(configuration: configuration, fixedWidth: fixedWidth)
    }

    private struct WinButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let fixedWidth: CGFloat?
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 13))
                .foregroundStyle(isEnabled ? WinTheme.label : WinTheme.disabledText)
                .lineLimit(1)
                .padding(.horizontal, fixedWidth == nil ? 12 : 0)
                .frame(width: fixedWidth, height: 24)
                .frame(minWidth: fixedWidth == nil ? 60 : nil)
                .background(
                    RoundedRectangle(cornerRadius: 2)
                        .fill(backgroundGradient)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(isEnabled ? WinTheme.buttonBorder : Color(red: 0.80, green: 0.80, blue: 0.80), lineWidth: 1)
                )
                .contentShape(Rectangle())
        }

        private var backgroundGradient: LinearGradient {
            if !isEnabled {
                return LinearGradient(colors: [WinTheme.buttonDisabledBackground, WinTheme.buttonDisabledBackground],
                                      startPoint: .top, endPoint: .bottom)
            }
            let top = configuration.isPressed ? Color(red: 0.86, green: 0.86, blue: 0.86) : WinTheme.buttonTop
            let bottom = configuration.isPressed ? Color(red: 0.79, green: 0.79, blue: 0.79) : WinTheme.buttonBottom
            return LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: - 下拉箭頭按鈕（可放在 WinCombo 或其他容器右側）

struct WinArrowMenu<Content: View>: View {
    var width: CGFloat = 20
    var height: CGFloat = 24
    @ViewBuilder var content: () -> Content

    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .heavy))
                .foregroundStyle(WinTheme.label)
                .frame(width: width, height: height)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

// MARK: - 下拉式輸入框（文字欄 + 右側下拉箭頭）

struct WinCombo<Field: View, MenuItems: View>: View {
    var height: CGFloat = 24
    @ViewBuilder var field: () -> Field
    @ViewBuilder var menu: () -> MenuItems

    var body: some View {
        HStack(spacing: 0) {
            field()
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(WinTheme.label)
                .padding(.leading, 7)
                .padding(.trailing, 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            WinArrowMenu(width: 20, height: height - 2) {
                menu()
            }
        }
        .frame(height: height)
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(WinTheme.fieldBorder, lineWidth: 1))
    }
}

// MARK: - 數字微調器（倣 Windows NumericUpDown）

struct WinNumberSpinner: View {
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...50
    var width: CGFloat = 46

    var body: some View {
        HStack(spacing: 0) {
            TextField("", value: Binding(
                get: { value },
                set: { value = min(max($0, range.lowerBound), range.upperBound) }
            ), format: .number)
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(WinTheme.label)
            .padding(.leading, 6)
            .frame(width: width - 17, height: 22)

            VStack(spacing: 0) {
                Button {
                    if value < range.upperBound { value += 1 }
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 6, weight: .heavy))
                        .frame(width: 16, height: 11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button {
                    if value > range.lowerBound { value -= 1 }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 6, weight: .heavy))
                        .frame(width: 16, height: 11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(WinTheme.label)
        }
        .frame(width: width, height: 24)
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 1.5).stroke(WinTheme.fieldBorder, lineWidth: 1))
    }
}

// MARK: - 橘色區塊標題（文字 + 底線）

struct WinSectionHeader: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 17))
                .foregroundStyle(WinTheme.orange)
                .padding(.leading, 3)
            Rectangle()
                .fill(WinTheme.orange)
                .frame(height: 2)
        }
    }
}

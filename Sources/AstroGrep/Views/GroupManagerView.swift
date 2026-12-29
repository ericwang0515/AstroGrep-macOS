import SwiftUI

/// 檔案類型群組管理（以 sheet 呈現）
struct GroupManagerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("File Types")
                    .font(.system(size: 15))
                    .foregroundStyle(WinTheme.orange)
                Text("Each group contains patterns separated by semicolons, e.g. *.swift;*.md. Use *.* or * to match all files.")
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Rectangle().fill(WinTheme.orange).frame(height: 2).padding(.horizontal, 16)
                .padding(.bottom, 10)

            List {
                ForEach($model.state.fileTypeGroups) { $group in
                    HStack(spacing: 8) {
                        TextField("Name", text: $group.name)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                            .frame(width: 140)
                        TextField("Patterns, e.g. *.swift;*.md", text: $group.patterns)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12))
                        Button(role: .destructive) {
                            model.deleteGroup(group.id)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Delete group")
                    }
                    .padding(.vertical, 3)
                }
            }
            .listStyle(.inset)

            Rectangle().fill(WinTheme.subtleBorder).frame(height: 1)

            HStack {
                Button("Add Group") { model.addGroup() }
                    .buttonStyle(WinButtonStyle())
                Spacer()
                Button("Done") {
                    model.syncSelectedGroup()
                    dismiss()
                }
                .buttonStyle(WinButtonStyle(fixedWidth: 80))
                .keyboardShortcut(.defaultAction)
            }
            .padding(12)
            .background(WinTheme.dialogBackground)
        }
        .frame(width: 640, height: 430)
        .background(Color.white)
        .winAppearance()
        .onDisappear {
            model.syncSelectedGroup()
        }
    }
}

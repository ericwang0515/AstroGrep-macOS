import SwiftUI

/// Exclusions 視窗（仿原版截圖：Enabled／Category／Type／Value／Options 表格 + Add／Edit／Delete／Restore Defaults／OK／Cancel）
struct ExclusionsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var originalRules: [ExclusionRule] = []
    @State private var selectedID: UUID?
    @State private var editingRule: ExclusionRule?
    @State private var editingIsNew = false
    @State private var showEditor = false

    private let enabledWidth: CGFloat = 56
    private let categoryWidth: CGFloat = 92
    private let typeWidth: CGFloat = 128
    private let optionsWidth: CGFloat = 88

    var body: some View {
        VStack(spacing: 0) {
            tableArea
                .padding(.horizontal, 16)
                .padding(.top, 16)
            buttonsRow
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 14)
        }
        .frame(width: 720, height: 508)
        .background(WinTheme.dialogBackground)
        .winAppearance()
        .onAppear {
            originalRules = model.state.exclusionRules
        }
        .sheet(isPresented: $showEditor) {
            if let rule = editingRule {
                ExclusionEditorView(rule: rule, isNew: editingIsNew) { saved in
                    if editingIsNew {
                        model.addExclusion(saved)
                    } else {
                        model.updateExclusion(saved)
                    }
                    selectedID = saved.id
                }
            }
        }
    }

    // MARK: - 表格

    private var tableArea: some View {
        VStack(spacing: 0) {
            headerRow
            Rectangle().fill(WinTheme.subtleBorder).frame(height: 1)
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.state.exclusionRules) { rule in
                        row(rule)
                    }
                }
            }
            .background(Color.white)
        }
        .background(Color.white)
        .overlay(Rectangle().stroke(WinTheme.fieldBorder, lineWidth: 1))
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            Button {
                model.toggleAllExclusions()
            } label: {
                Text("Enabled")
                    .font(.system(size: 12))
                    .foregroundStyle(WinTheme.label)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: enabledWidth)
            .help("Click to enable or disable all exclusions")

            headerCell("Category", width: categoryWidth)
            headerCell("Type", width: typeWidth)
            headerCell("Value", width: nil)
            headerCell("Options", width: optionsWidth)
        }
        .frame(height: 22)
        .background(Color(red: 0.992, green: 0.992, blue: 0.992))
    }

    @ViewBuilder
    private func headerCell(_ title: String, width: CGFloat?) -> some View {
        let label = Text(title)
            .font(.system(size: 12))
            .foregroundStyle(WinTheme.label)
            .lineLimit(1)
            .padding(.leading, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Rectangle().fill(WinTheme.headerSeparator).frame(width: 1)
            }
        if let width {
            label.frame(width: width)
        } else {
            label
        }
    }

    private func row(_ rule: ExclusionRule) -> some View {
        let selected = selectedID == rule.id
        return HStack(spacing: 0) {
            Toggle("", isOn: Binding(
                get: { rule.enabled },
                set: { model.setExclusionEnabled(rule.id, $0) }
            ))
            .toggleStyle(WinCheckboxToggleStyle())
            .frame(width: enabledWidth, alignment: .center)

            cellText(rule.category.rawValue, width: categoryWidth)
            cellText(rule.type.rawValue, width: typeWidth)
            cellText(rule.value, width: nil)
            cellText(rule.option.rawValue, width: optionsWidth)
        }
        .frame(height: 19)
        .background(selected ? WinTheme.listSelection : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture { selectedID = rule.id }
        .contextMenu {
            Button("Edit...") { startEdit(rule) }
            Button("Delete") { delete(rule) }
        }
    }

    @ViewBuilder
    private func cellText(_ text: String, width: CGFloat?) -> some View {
        let label = Text(text)
            .font(.system(size: 12))
            .foregroundStyle(WinTheme.label)
            .lineLimit(1)
            .padding(.leading, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
        if let width {
            label.frame(width: width, alignment: .leading)
        } else {
            label
        }
    }

    // MARK: - 按鈕列

    private var buttonsRow: some View {
        HStack(spacing: 6) {
            Button("Add...") { startAdd() }
                .buttonStyle(WinButtonStyle(fixedWidth: 74))
            Button("Edit...") { if let rule = selectedRule { startEdit(rule) } }
                .buttonStyle(WinButtonStyle(fixedWidth: 74))
                .disabled(selectedRule == nil)
            Button("Delete") { deleteSelected() }
                .buttonStyle(WinButtonStyle(fixedWidth: 74))
                .disabled(selectedRule == nil)
            Button("Restore Defaults") {
                model.restoreDefaultExclusions()
                selectedID = nil
            }
            .buttonStyle(WinButtonStyle(fixedWidth: 120))
            Spacer(minLength: 8)
            Button("OK") { dismiss() }
                .buttonStyle(WinButtonStyle(fixedWidth: 74))
                .keyboardShortcut(.defaultAction)
            Button("Cancel") {
                model.state.exclusionRules = originalRules
                dismiss()
            }
            .buttonStyle(WinButtonStyle(fixedWidth: 74))
            .keyboardShortcut(.cancelAction)
        }
    }

    // MARK: - 動作

    private var selectedRule: ExclusionRule? {
        guard let selectedID else { return nil }
        return model.state.exclusionRules.first { $0.id == selectedID }
    }

    private func startAdd() {
        editingRule = ExclusionRule(enabled: true, category: .file, type: .fileExtension, value: "", option: .equals)
        editingIsNew = true
        showEditor = true
    }

    private func startEdit(_ rule: ExclusionRule) {
        editingRule = rule
        editingIsNew = false
        showEditor = true
    }

    private func delete(_ rule: ExclusionRule) {
        model.deleteExclusion(rule.id)
        if selectedID == rule.id { selectedID = nil }
    }

    private func deleteSelected() {
        guard let selectedID else { return }
        model.deleteExclusion(selectedID)
        self.selectedID = nil
    }
}

// MARK: - 新增／編輯單一排除規則

struct ExclusionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ExclusionRule
    let isNew: Bool
    let onSave: (ExclusionRule) -> Void

    init(rule: ExclusionRule, isNew: Bool, onSave: @escaping (ExclusionRule) -> Void) {
        _draft = State(initialValue: rule)
        self.isNew = isNew
        self.onSave = onSave
    }

    private var canSave: Bool {
        !draft.type.needsValue || !draft.value.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isNew ? "Add Exclusion" : "Edit Exclusion")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WinTheme.label)
                .padding(.bottom, 12)

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    fieldLabel("Category:")
                    Picker("Category", selection: $draft.category) {
                        ForEach(ExclusionCategory.allCases, id: \.self) { category in
                            Text(category.rawValue).tag(category)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                }
                GridRow {
                    fieldLabel("Type:")
                    Picker("Type", selection: $draft.type) {
                        ForEach(ExclusionType.available(for: draft.category), id: \.self) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                }
                GridRow {
                    fieldLabel("Value:")
                    TextField(draft.type.valuePlaceholder, text: $draft.value)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(width: 210)
                        .disabled(!draft.type.needsValue)
                }
                GridRow {
                    fieldLabel("Options:")
                    Picker("Options", selection: $draft.option) {
                        ForEach(ExclusionOption.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 170)
                    .disabled(!draft.type.isOptionEditable)
                }
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    Toggle("Enabled", isOn: $draft.enabled)
                        .toggleStyle(WinCheckboxToggleStyle())
                }
            }
            .onChange(of: draft.category) { _, newCategory in
                let available = ExclusionType.available(for: newCategory)
                if !available.contains(draft.type), let first = available.first {
                    draft.type = first
                }
                draft.option = draft.type.defaultOption
                if !draft.type.needsValue { draft.value = "" }
            }
            .onChange(of: draft.type) { _, _ in
                draft.option = draft.type.defaultOption
                if !draft.type.needsValue { draft.value = "" }
            }

            HStack(spacing: 8) {
                Spacer()
                Button("OK") { save() }
                    .buttonStyle(WinButtonStyle(fixedWidth: 74))
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
                Button("Cancel") { dismiss() }
                    .buttonStyle(WinButtonStyle(fixedWidth: 74))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 16)
        }
        .padding(18)
        .frame(width: 380)
        .background(WinTheme.dialogBackground)
        .winAppearance()
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(WinTheme.label)
    }

    private func save() {
        var rule = draft
        if !rule.type.needsValue { rule.value = "" }
        if !rule.type.isOptionEditable { rule.option = .equals }
        rule.value = rule.value.trimmingCharacters(in: .whitespaces)
        onSave(rule)
        dismiss()
    }
}

import SwiftUI
import AppKit

/// 主視窗（仿原版 AstroGrep：左側搜尋面板、右側結果清單 + 預覽、底部狀態列）
struct MainView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                SearchPanelView()
                    .frame(width: 300)
                Rectangle()
                    .fill(WinTheme.divider)
                    .frame(width: 1)
                rightPane
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(WinTheme.statusSeparator)
                .frame(height: 1)
            StatusBarView()
        }
        .background(Color.white)
        .winAppearance()
        .navigationTitle(model.windowTitle)
        .frame(minWidth: 900, minHeight: 600)
        .sheet(isPresented: $model.showGroupManager) {
            GroupManagerView().environmentObject(model)
        }
        .sheet(isPresented: $model.showExclusions) {
            ExclusionsView().environmentObject(model)
        }
        .sheet(isPresented: $model.showOptions) {
            OptionsView(draft: model.state).environmentObject(model)
        }
        .sheet(isPresented: $model.showAbout) {
            AboutView()
        }
        .sheet(isPresented: $model.showPrintDialog) {
            PrintDialogView().environmentObject(model)
        }
        .alert("AstroGrep", isPresented: alertBinding) {
            if let fallback = model.alertFallbackResult {
                Button("Open with Default App") {
                    model.alertMessage = nil
                    model.alertFallbackResult = nil
                    model.openWithDefaultApp(fallback)
                }
            }
            Button("OK", role: .cancel) {
                model.alertMessage = nil
                model.alertFallbackResult = nil
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            model.saveNow()
        }
    }

    /// 右側：上方結果清單（約 1/3）、下方預覽（約 2/3）；Show File Names Only 時只顯示清單
    private var rightPane: some View {
        GeometryReader { geo in
            let showPreview = !model.state.showFileNamesOnly
            let listHeight: CGFloat = showPreview ? max(120, (geo.size.height * 0.34).rounded()) : geo.size.height
            VStack(spacing: 0) {
                ResultsTableView()
                    .frame(width: geo.size.width, height: listHeight)
                if showPreview {
                    Rectangle()
                        .fill(WinTheme.subtleBorder)
                        .frame(width: geo.size.width, height: 1)
                    PreviewView()
                        .frame(width: geo.size.width, height: max(0, geo.size.height - listHeight - 1))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var alertBinding: Binding<Bool> {
        Binding(get: { model.alertMessage != nil }, set: {
            if !$0 {
                model.alertMessage = nil
                model.alertFallbackResult = nil
            }
        })
    }
}

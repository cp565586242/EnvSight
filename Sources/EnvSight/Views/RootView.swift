import SwiftUI
import EnvSightCore

struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ZStack {
            if state.snapshot == nil {
                LoadingView(phase: state.scanPhase)
            } else {
                HStack(spacing: 0) {
                    SidebarView()
                        .frame(width: ESLayout.sidebarWidth)
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(ESColor.canvas)
                }
                .ignoresSafeArea(.container, edges: .top)
            }

            toastLayer
            nginxEditorLayer
            confirmLayer
        }
        .frame(minWidth: 1120, minHeight: 720)
        .background(WindowConfigurator())
        .background(ESColor.canvas)
        .animation(.easeOut(duration: 0.16), value: state.toast?.id)
        .animation(.easeOut(duration: 0.16), value: state.pendingAction?.id)
        .animation(.easeOut(duration: 0.16), value: state.nginxEditor?.id)
    }

    @ViewBuilder
    private var content: some View {
        switch state.selectedSection {
        case .overview:
            OverviewView()
        case .tools:
            ToolLibraryView()
        case .versions:
            VersionsView()
        case .packages:
            PackageCenterView()
        case .health:
            HealthCheckView()
        case .services:
            ServicesView()
        }
    }

    @ViewBuilder
    private var toastLayer: some View {
        if let toast = state.toast {
            VStack {
                HStack {
                    Spacer(minLength: 0)
                    ToastView(toast: toast, onClose: { state.toast = nil })
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 32)
            .padding(.trailing, 22)
            .padding(.leading, ESLayout.sidebarWidth + 22)
            .transition(.opacity)
            .zIndex(10)
        }
    }

    @ViewBuilder
    private var nginxEditorLayer: some View {
        if let editor = state.nginxEditor {
            NginxEditorOverlay(context: editor, onCancel: { state.closeNginxEditor() })
                .zIndex(15)
        }
    }

    @ViewBuilder
    private var confirmLayer: some View {
        if let pending = state.pendingAction {
            ConfirmOverlay(
                pending: pending,
                isPerforming: state.isPerformingAction,
                onCancel: { state.cancelPendingAction() },
                onConfirm: { state.confirmPendingAction() }
            )
            .zIndex(20)
        }
    }
}

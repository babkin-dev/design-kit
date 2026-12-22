#if os(macOS)
import SwiftUI

extension EnvironmentValues {
    @Entry var embeddedSettings = false
}

/// Keep a settings panel in the window's coordinate space, even during live resize.
/// A nested system dialog still uses the window's normal sheet presentation.
public extension View {
    func workspaceSettings<Panel: View>(isPresented: Binding<Bool>, @ViewBuilder panel: @escaping (CGSize) -> Panel) -> some View {
        modifier(WorkspaceSettings(isPresented: isPresented, panel: panel))
    }
}

private struct WorkspaceSettings<Panel: View>: ViewModifier {
    @Environment(\.kitTheme) private var theme
    @Environment(\.workspaceFullScreen) private var fullScreen
    @Binding var isPresented: Bool
    let panel: (CGSize) -> Panel

    func body(content: Content) -> some View {
        content
            .disabled(isPresented)
            .allowsHitTesting(!isPresented)
            .accessibilityHidden(isPresented)
            .overlay {
                if isPresented {
                    GeometryReader { proxy in
                        let top = fullScreen ? 0 : theme.metrics.pageInset
                        let room = CGSize(width: proxy.size.width, height: max(0, proxy.size.height - top))
                        ZStack {
                            Color.black.opacity(0.32)
                                .contentShape(Rectangle())
                                .onTapGesture { isPresented = false }
                                .accessibilityHidden(true)
                            panel(room)
                                .environment(\.embeddedSettings, true)
                                .onExitCommand { isPresented = false }
                                .workspaceFocusAndScrollRule()
                                .contentShape(Rectangle())
                                .accessibilityElement(children: .contain)
                                .accessibilityAddTraits(.isModal)
                                .shadow(color: .black.opacity(0.22), radius: theme.metrics.itemGap)
                                .frame(width: room.width, height: room.height)
                                .padding(.top, top)
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                    }
                }
            }
    }
}
#endif

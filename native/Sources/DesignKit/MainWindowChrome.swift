#if os(macOS)
import AppKit
import SwiftUI

/// Keep the native sidebar and toolbar on one continuous workspace.
public struct MainWindowChrome: ViewModifier {
    #if DEBUG
    @Environment(\.colorScheme) private var inheritedScheme
    #endif
    public init() {}

    public func body(content: Content) -> some View {
        chrome(content)
            #if DEBUG
            .environment(\.colorScheme, CaptureAppearance.shared.scheme ?? inheritedScheme)
            #endif
            .scrollIndicators(.never)
            .modifier(KeyboardFocusEffect())
    }

    @ViewBuilder private func chrome(_ content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.containerBackground(.clear, for: .window)
                .windowToolbarFullScreenVisibility(.onHover)
        } else { content }
    }
}

// SwiftUI resets scroll indicator visibility and the tint at each presentation boundary,
// so a sheet's or popover's stock pickers would turn blue again.
public extension View {
    nonisolated func workspaceSheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                                                  @ViewBuilder content: @escaping () -> Content) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content().modifier(WorkspaceControls())
        }
    }

    nonisolated func workspaceSheet<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil,
                                                                      @ViewBuilder content: @escaping (Item) -> Content) -> some View {
        sheet(item: item, onDismiss: onDismiss) { item in
            content(item).modifier(WorkspaceControls())
        }
    }

    func workspacePopover<Content: View>(
        isPresented: Binding<Bool>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(WorkspacePopover(isPresented: isPresented, attachmentAnchor: attachmentAnchor,
                                  arrowEdge: arrowEdge, payload: content))
    }
}

// Keep SwiftUI’s opaque popover type inside the package so optimized clients can link it.
private struct WorkspaceControls: ViewModifier {
    @Environment(\.kitTheme) private var theme
    func body(content: Content) -> some View {
        content.scrollIndicators(.never).modifier(KeyboardFocusEffect()).tint(theme.colors.neutralTint)
    }
}

private struct WorkspacePopover<Payload: View>: ViewModifier {
    @Environment(\.kitTheme) private var theme
    let isPresented: Binding<Bool>
    let attachmentAnchor: PopoverAttachmentAnchor
    let arrowEdge: Edge?
    let payload: () -> Payload

    func body(content: Content) -> some View {
        content.popover(isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge) {
            payload().scrollIndicators(.never).modifier(KeyboardFocusEffect()).tint(theme.colors.neutralTint)
        }
    }
}

/// SwiftUI rings whatever it focuses when a window or presentation opens, even when the person
/// never chose it. The ring stays hidden until Tab or Shift-Tab and hides again at the next click.
/// A presentation resets the environment, so each sheet and popover applies this again.
public struct KeyboardFocusEffect: ViewModifier {
    @State private var navigatingByKeyboard = false
    @State private var monitor: Any?

    // workspaceSheet is nonisolated, and it builds this inside the presentation.
    nonisolated public init() {}

    public func body(content: Content) -> some View {
        content
            .focusEffectDisabled(!navigatingByKeyboard)
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { event in
                    if event.type != .keyDown { navigatingByKeyboard = false }
                    else if event.keyCode == 48 { navigatingByKeyboard = true } // Tab or Shift-Tab
                    return event
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}

public extension View {
    /// The window's focus, scrollbar and tint rule for a surface the kit does not present itself
    /// (a stock `.sheet`, a menu-bar panel, a separate window).
    func workspaceFocusAndScrollRule() -> some View {
        modifier(WorkspaceControls())
    }
}

/// One uninterrupted workspace through the toolbar, including folder pages and
/// fixed Calendar headers whose scroll views do not touch the window's top edge.
/// Remove the automatic top edge rather than soften it. Native controls keep
/// their own system backgrounds and shadows.
public struct PageToolbarEdge: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else if #available(macOS 15.0, *) {
            content.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else { content }
        #else
        if #available(macOS 15.0, *) {
            content.toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        } else { content }
        #endif
    }
}
#endif

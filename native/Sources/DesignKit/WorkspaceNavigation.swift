#if os(macOS)
import AppKit
import Observation
import SwiftUI

/// An explicit choice in the current size class lasts until the window grows.
@MainActor @Observable public final class WorkspaceSidebarState {
    private var preferred: Bool
    private var narrow = false
    private var manual = false
    private let save: (Bool) -> Void

    public init(shown: Bool = true, save: @escaping (Bool) -> Void = { _ in }) {
        preferred = shown
        self.save = save
    }

    public var shown: Bool {
        get { narrow ? manual : preferred }
        set {
            if narrow {
                manual = newValue
            } else if preferred != newValue {
                preferred = newValue
                save(newValue)
            }
        }
    }

    public func resize(width: CGFloat, threshold: CGFloat = WorkspacePane.defaultBreakpoint) {
        guard width.isFinite, width > 0 else { return }
        let next = WorkspacePane.collapses(width: width, below: threshold)
        guard narrow != next else { return }
        narrow = next
        manual = false
    }
}

/// Place above scrolling detail content. The host can own its own history commands.
public struct WorkspaceBackBar: View {
    @Environment(\.kitTheme) private var theme
    @Environment(\.workspaceHeadingInset) private var inset
    private let title: String
    private let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        WorkspaceBackButton(title: title, action: action)
            .padding(.leading, inset)
            .padding(.horizontal, theme.metrics.pageInset)
            .padding(.top, theme.metrics.pageInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .preference(key: WorkspaceHeadingKey.self, value: true)
            .accessibilityIdentifier("workspace.back")
            .aboveScrollingContent()
    }
}

public extension View {
    /// Preserve the list, its filters and its scroll position while a detail is presented.
    func workspaceDetail<Detail: View>(isPresented: Bool, backTitle: String, enabled: Bool = true,
                                      close: @escaping () -> Void, @ViewBuilder detail: () -> Detail) -> some View {
        self
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .opacity(isPresented ? 0 : 1)
            .allowsHitTesting(!isPresented)
            .accessibilityHidden(isPresented)
            .disabled(isPresented)
            .overlay {
                if isPresented {
                    VStack(spacing: 0) {
                        WorkspaceBackBar(title: backTitle, action: close)
                            .keyboardShortcut("[", modifiers: .command)
                            .disabled(!enabled)
                        // AppKit extends a scroll view into the title bar unless the detail clips its own bounds.
                        detail().environment(\.workspaceHeadingInset, 0)
                            .clipped()
                            .background(SystemsDesign.pageBackground)
                            .modifier(PageToolbarEdge())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(BackMouseButton(enabled: enabled, action: close))
                }
            }
    }
}

struct BackMouseButton: NSViewRepresentable {
    var enabled: Bool
    let action: () -> Void
    func makeNSView(context: Context) -> Observer { Observer() }
    func updateNSView(_ view: Observer, context: Context) { view.action = enabled && context.environment.isEnabled ? action : nil }
    static func dismantleNSView(_ view: Observer, coordinator: ()) { view.stop() }

    @MainActor final class Observer: NSView {
        var action: (() -> Void)?
        private var token: Any?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            token = NSEvent.addLocalMonitorForEvents(matching: .otherMouseDown) { [weak self] event in
                guard event.buttonNumber == 3 else { return event }
                let handled = MainActor.assumeIsolated {
                    guard let self, let action = self.action, let window = self.window,
                          event.window === window, window.isKeyWindow, window.attachedSheet == nil,
                          !self.isHiddenOrHasHiddenAncestor else { return false }
                    action()
                    return true
                }
                return handled ? nil : event
            }
        }

        func stop() {
            if let token { NSEvent.removeMonitor(token) }
            token = nil
        }
    }
}
#endif

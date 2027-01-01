#if os(macOS)
import AppKit
import SwiftUI

public struct WorkspaceBackButton: View {
    let title: String
    let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) { Label(title, systemImage: "chevron.left").lineLimit(1) }
            .buttonStyle(.quiet)
            .help("Back to \(title)")
            .accessibilityLabel("Back to \(title)")
    }
}

/// Keep the heading next to the window buttons. At narrow widths the actions can
/// use the full width below the title without duplicating popover or focus state.
private struct HeadingLayout: Layout {
    let inset: CGFloat
    let itemGap: CGFloat
    let rowGap: CGFloat

    private func frames(width: CGFloat, views: Subviews) -> (title: CGRect, actions: CGRect) {
        let actions = views[1].sizeThatFits(.unspecified)
        let room = max(0, width - inset)
        let beside = room - actions.width - itemGap
        let wrap = actions.width > 0 && beside < min(140, views[0].sizeThatFits(.unspecified).width)
        let title = views[0].sizeThatFits(.init(width: wrap ? room : max(0, beside), height: nil))
        let height = wrap ? title.height : max(title.height, actions.height)
        return (CGRect(origin: CGPoint(x: inset, y: (height - title.height) / 2), size: title),
                CGRect(origin: CGPoint(x: width - actions.width, y: wrap ? height + rowGap : (height - actions.height) / 2), size: actions))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? inset + subviews[0].sizeThatFits(.unspecified).width + itemGap + subviews[1].sizeThatFits(.unspecified).width
        let layout = frames(width: width, views: subviews)
        return CGSize(width: width, height: max(layout.title.maxY, layout.actions.maxY))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let layout = frames(width: bounds.width, views: subviews)
        for (view, frame) in zip(subviews, [layout.title, layout.actions]) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading, proposal: .init(frame.size))
        }
    }
}

public extension EnvironmentValues {
    @Entry var workspaceHeadingInset: CGFloat = 0
    @Entry var workspaceFullScreen = false
}

public struct WorkspaceHeadingKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

public struct WorkspaceHeading<Identity: View, Controls: View>: View {
    @Environment(\.kitTheme) private var theme
    let identity: Identity
    let controls: Controls
    @Environment(\.workspaceHeadingInset) private var inset

    public init(@ViewBuilder identity: () -> Identity, @ViewBuilder controls: () -> Controls) {
        self.identity = identity()
        self.controls = controls()
    }

    public var body: some View {
        HeadingLayout(inset: inset, itemGap: theme.metrics.itemGap, rowGap: theme.metrics.rowGap) {
            identity.font(theme.type.pageTitleFont)
            HStack(spacing: theme.metrics.rowGap) { controls }.fixedSize()
        }
        .workspaceHeadingMargins()
        .aboveScrollingContent()
    }
}

public enum WorkspaceMetrics {
    public static let headingMargin = SystemsDesign.pageInset + DesignTokens.Space.tight

    public static func headingInset(sidebarShown: Bool, fullScreen: Bool) -> CGFloat {
        sidebarShown || fullScreen ? 0 : DesignTokens.Workspace.trafficLightInset
    }

    public static func sidebarTop(fullScreen: Bool) -> CGFloat {
        fullScreen ? DesignTokens.Space.row : DesignTokens.Workspace.toolbarHeight - DesignTokens.Space.row
    }
}

extension View {
    /// Under a window toolbar a scroll view reaches up to the window's top edge, past its own
    /// frame, and takes the clicks meant for a row pinned above it. Keep that row in front.
    func aboveScrollingContent() -> some View { zIndex(1) }
}

public extension View {
    func workspaceHeadingMargins(trailing: CGFloat? = nil) -> some View {
        ThemeReader { theme in
            let margin = theme.metrics.pageInset + DesignTokens.Space.tight
            self.padding(.leading, margin)
                .padding(.trailing, trailing ?? margin)
                .padding(.top, DesignTokens.Space.item)
                .padding(.bottom, DesignTokens.Space.row)
                .preference(key: WorkspaceHeadingKey.self, value: true)
        }
    }

    func workspaceWindow(sidebarShown: Bool) -> some View {
        modifier(WorkspaceWindowMode(sidebarShown: sidebarShown))
    }

    func workspaceWindow(sidebarShown: Bool, fullScreen: Bool) -> some View {
        ThemeReader { theme in
            self.environment(\.workspaceHeadingInset, WorkspaceMetrics.headingInset(sidebarShown: sidebarShown, fullScreen: fullScreen))
                .environment(\.workspaceFullScreen, fullScreen)
                .background(theme.colors.chromeBackground)
                .ignoresSafeArea(.container, edges: .top)
        }
    }

    func workspacePanel(sidebarShown: Bool) -> some View {
        modifier(WorkspacePanel(sidebarShown: sidebarShown))
    }
}

private struct WorkspaceWindowMode: ViewModifier {
    let sidebarShown: Bool
    @State private var fullScreen = false

    func body(content: Content) -> some View {
        content.workspaceWindow(sidebarShown: sidebarShown, fullScreen: fullScreen)
            .background { FullScreenHidesToolbar(fullScreen: $fullScreen) }
    }
}

/// AppKit detaches the toolbar over the first row. Hide it only after entry so the window fills the screen.
private struct FullScreenHidesToolbar: NSViewRepresentable {
    @Binding var fullScreen: Bool

    func makeNSView(context: Context) -> Watcher {
        let watcher = Watcher()
        watcher.changed = { fullScreen = $0 }
        return watcher
    }
    func updateNSView(_ view: Watcher, context: Context) { view.apply() }

    final class Watcher: NSView {
        /// Full screen reached and not yet being left: the only time the toolbar may go.
        private var settled = false
        var changed: ((Bool) -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            // A style alone leaves an item-free window with compact title-bar controls.
            if window.styleMask.contains(.titled), window.toolbar == nil {
                window.toolbarStyle = .unified
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                let toolbar = NSToolbar(identifier: "DesignKit.Workspace")
                if #unavailable(macOS 15) { toolbar.showsBaselineSeparator = false }
                window.toolbar = toolbar
            }
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(hide), name: NSWindow.didEnterFullScreenNotification, object: window)
            center.addObserver(self, selector: #selector(show), name: NSWindow.willExitFullScreenNotification, object: window)
            center.addObserver(self, selector: #selector(left), name: NSWindow.didExitFullScreenNotification, object: window)
            center.addObserver(self, selector: #selector(apply), name: NSWindow.didUpdateNotification, object: window)
            apply()
        }

        /// SwiftUI can show the toolbar again when it rebuilds its items.
        @objc func apply() {
            guard let window, settled, window.toolbar?.isVisible == true else { return }
            window.toolbar?.isVisible = false
            // Hiding the toolbar puts a full-screen window back at its windowed size.
            if window.styleMask.contains(.fullScreen), let screen = window.screen, window.frame != screen.frame { window.setFrame(screen.frame, display: true) }
        }

        @objc private func hide() { settled = true; changed?(true); apply() }
        @objc private func show() { settled = false; changed?(false); window?.toolbar?.isVisible = true }
        @objc private func left() { settled = false; changed?(false); window?.toolbar?.isVisible = true }
    }
}

private struct WorkspacePanel: ViewModifier {
    @Environment(\.kitTheme) private var theme
    let sidebarShown: Bool
    @State private var hasHeading = false
    @Environment(\.workspaceHeadingInset) private var inset

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.metrics.panelRadius, style: .continuous)
        // Scrolling details without a pinned heading must clear the window buttons throughout a scroll.
        Group {
            #if DEBUG
            if let folder = WorkspaceCapture<Content>.folder {
                WorkspaceCapture(folder: folder, sidebar: sidebarShown, page: content)
            } else { content }
            #else
            content
            #endif
        }
            .padding(.top, inset > 0 && !hasHeading ? DesignTokens.Workspace.toolbarHeight : 0)
            .onPreferenceChange(WorkspaceHeadingKey.self) { hasHeading = $0 }
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.colors.pageBackground, in: shape)
            .overlay { shape.strokeBorder(theme.colors.cardOutline.opacity(0.8)).allowsHitTesting(false) }
            .clipShape(shape)
            .padding([.top, .trailing, .bottom], SystemsDesign.panelInset)
            .padding(.leading, sidebarShown ? 0 : SystemsDesign.panelInset)
    }
}

public struct WorkspaceSidebarFrame<Rows: View, Footer: View>: View {
    @Environment(\.kitTheme) private var theme
    let rows: Rows
    let footer: Footer
    @Environment(\.workspaceFullScreen) private var fullScreen

    public init(@ViewBuilder rows: () -> Rows, @ViewBuilder footer: () -> Footer) {
        self.rows = rows()
        self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Space.tight) { rows }
                    .padding(theme.metrics.rowGap)
            }
            .scrollIndicators(.never)
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) { footer }
                .padding([.horizontal, .bottom], theme.metrics.rowGap)
        }
        .frame(width: theme.metrics.sidebarWidth)
        .padding(.top, WorkspaceMetrics.sidebarTop(fullScreen: fullScreen))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sidebar")
    }
}

public struct WorkspaceAppFooter<Update: View>: View {
    @Environment(\.kitTheme) private var theme
    let name: String
    let version: String
    let attention: String?
    let open: () -> Void
    let whatsNew: () -> Void
    let update: Update

    public init(name: String, version: String, attention: String? = nil, open: @escaping () -> Void,
                whatsNew: @escaping () -> Void, @ViewBuilder update: () -> Update) {
        self.name = name
        self.version = version
        self.attention = attention
        self.open = open
        self.whatsNew = whatsNew
        self.update = update()
    }

    public var body: some View {
        SystemsHairline().padding(.horizontal, theme.metrics.rowGap).padding(.bottom, theme.metrics.rowGap)
        update
        SidebarFooterRow(help: attention ?? "Settings", open: open, whatsNew: whatsNew) {
            HStack(spacing: theme.metrics.rowGap) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable().interpolation(.high)
                    .frame(width: DesignTokens.Workspace.footerIcon, height: DesignTokens.Workspace.footerIcon)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(theme.type.bodyFont.weight(.medium))
                    if !version.isEmpty { Text(version).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle) }
                }
                if attention != nil {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(theme.colors.warning).imageScale(.small)
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityLabel([name, version, attention ?? "Settings"].joined(separator: ", "))
        }
    }
}

public struct WorkspaceUpdateRow: View {
    @Environment(\.kitTheme) private var theme
    let app: String
    let version: String
    let detail: String?
    let notes: String?
    let skip: (() -> Void)?
    let canInstall: Bool
    let install: () -> Void
    @State private var showsNotes = false

    public init(app: String, version: String, detail: String? = nil, notes: String? = nil,
                skip: (() -> Void)? = nil, canInstall: Bool = true, install: @escaping () -> Void) {
        self.app = app
        self.version = version
        self.detail = detail
        self.notes = notes
        self.skip = skip
        self.canInstall = canInstall
        self.install = install
    }

    public var body: some View {
        let title = "Install \(app) \(version)"
        VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
            WorkspaceRow(title: title, symbol: "arrow.down.circle.fill", count: nil, selected: false, action: install)
                .disabled(!canInstall)
                .help(detail ?? title)
                .accessibilityHint(detail ?? title)
                .accessibilityIdentifier("workspace.update")
            if let detail {
                Text(detail).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, theme.metrics.rowGap)
            }
        }
        .contextMenu {
            if let notes, !notes.isEmpty { Button("What’s New") { showsNotes = true } }
            if let skip { Button("Skip This Version", action: skip) }
        }
        .workspacePopover(isPresented: $showsNotes) {
            ScrollView { Text(notes ?? "").padding() }
                .frame(width: DesignTokens.Size.menuWidth, height: DesignTokens.Size.chartHeight)
        }
    }
}
#endif

#if os(macOS)
import AppKit
import SwiftUI

public extension AppAppearance {
    /// `nil` hands the choice back to the system, so System follows it live.
    @MainActor func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// A page, group or folder in a sidebar, and a pane in Settings: 8 pt in from the column's
/// edges, one hover and one selected fill. Symbols share one 20 pt column so titles align.
public struct WorkspaceRow: View {
    let title: String
    let symbol: String
    let color: Color?
    let count: Int?
    let selected: Bool
    /// A group row: nil for a page, else whether the group is open.
    let disclosure: Bool?
    let compact: Bool
    let action: () -> Void
    let menu: (() -> AnyView)?
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(title: String, symbol: String, color: Color? = nil, count: Int?, selected: Bool, disclosure: Bool? = nil,
                compact: Bool = false, action: @escaping () -> Void, menu: (() -> AnyView)? = nil) {
        self.title = title; self.symbol = symbol; self.color = color; self.count = count; self.selected = selected
        self.disclosure = disclosure; self.compact = compact; self.action = action; self.menu = menu
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.Space.row) {
                Image(systemName: symbol)
                    .font(.system(size: compact ? DesignTokens.FontSize.caption : DesignTokens.FontSize.body, weight: .medium))
                    .foregroundStyle(color ?? (selected ? Color.primary : Color.secondary))
                    .frame(width: DesignTokens.Workspace.symbolWidth)
                Text(title).fontWeight(selected || disclosure != nil ? .medium : .regular).lineLimit(1)
                Spacer(minLength: DesignTokens.Space.tight)
                if let count { Text(count, format: .number).font(SystemsDesign.captionFont).monospacedDigit().foregroundStyle(.secondary) }
                if let disclosure {
                    Image(systemName: "chevron.right").font(.system(size: DesignTokens.FontSize.eyebrow, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(disclosure ? 90 : 0))
                }
            }
            .font(SystemsDesign.bodyFont)
            .padding(.horizontal, DesignTokens.Space.row)
            .frame(height: compact ? DesignTokens.Workspace.compactRowHeight : DesignTokens.Workspace.rowHeight)
            .background(selected ? SystemsDesign.selectedFill : hovered ? SystemsDesign.hoverFill : .clear, in: .rect(cornerRadius: SystemsDesign.controlRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(DesignMotion.respecting(reduceMotion, DesignMotion.quick), value: disclosure)
        .contextMenu { if let menu { menu() } }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(title)
        .accessibilityValue(count.map(String.init) ?? (disclosure.map { $0 ? "Expanded" : "Collapsed" } ?? ""))
        .help(title)
    }
}

/// The foot of an app's sidebar: who or what the app is (a click opens Settings), then
/// What's New and the appearance switch (System, Light, Dark) as icons beside it. The
/// whole row greys on hover.
public struct SidebarFooterRow<Label: View>: View {
    let help: String
    let open: () -> Void
    let whatsNew: () -> Void
    @ViewBuilder let label: Label
    @AppStorage(AppAppearance.key) private var stored = AppAppearance.system.rawValue
    @State private var hovered = false

    public init(help: String, open: @escaping () -> Void, whatsNew: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.help = help; self.open = open; self.whatsNew = whatsNew; self.label = label()
    }

    public var body: some View {
        let current = AppAppearance(rawValue: stored) ?? .system
        HStack(spacing: DesignTokens.Space.tight) {
            Button(action: open) {
                label.frame(maxHeight: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // The label takes its width before the empty stretch beside it.
            .layoutPriority(1)
            .help(help)
            .accessibilityIdentifier("workspace.account")
            // The rest of the row opens Settings too, as the label does.
            Button(action: open) { Color.clear.contentShape(Rectangle()) }
                .buttonStyle(.plain).accessibilityHidden(true)
            FeedRowAction("What’s New", symbol: "sparkles", action: whatsNew)
                .accessibilityIdentifier("workspace.whatsNew")
            FeedRowAction("Appearance: \(current.title). Click for \(current.next.title).", symbol: current.symbol) {
                stored = current.next.rawValue
                current.next.apply()
            }
            .accessibilityIdentifier("workspace.appearance")
        }
        .padding(.leading, DesignTokens.Space.row)
        .padding(.trailing, DesignTokens.Space.tight)
        .frame(height: DesignTokens.Workspace.footerHeight)
        .background(hovered ? SystemsDesign.hoverFill : .clear, in: .rect(cornerRadius: SystemsDesign.controlRadius))
        .onHover { hovered = $0 }
    }
}

/// What a Settings panel lists on its left.
public protocol SettingsPanelPane: Hashable {
    var title: String { get }
    var symbol: String { get }
    /// For UI tests: "settings.pane." and this.
    var identifier: String { get }
}

/// One group of panes under a small heading; a nil title is a group without one.
public struct SettingsPanelSection<Pane: SettingsPanelPane>: Identifiable {
    public let title: String?
    public let panes: [Pane]
    public var id: String { title ?? panes.map(\.identifier).joined(separator: ",") }

    public init(_ title: String?, _ panes: [Pane]) { self.title = title; self.panes = panes }
}

extension SettingsPanelSection: Sendable where Pane: Sendable {}

/// Settings as a panel over an app's window: "Settings" and its close button on top, the
/// panes on the left under their group headings (a lead row, such as your account, above
/// them), the chosen pane beside them. The X, Esc or a click on the window beside it closes
/// it. Present it as a sheet; it is sized to the window it sits on.
public struct SettingsPanelShell<Pane: SettingsPanelPane, Lead: View, Content: View>: View {
    @Environment(\.embeddedSettings) private var embedded
    let sections: [SettingsPanelSection<Pane>]
    @Binding var selection: Pane
    let available: CGSize?
    let close: () -> Void
    @ViewBuilder let lead: Lead
    @ViewBuilder let content: (Pane) -> Content

    public init(sections: [SettingsPanelSection<Pane>], selection: Binding<Pane>, available: CGSize?, close: @escaping () -> Void,
                @ViewBuilder lead: () -> Lead, @ViewBuilder content: @escaping (Pane) -> Content) {
        self.sections = sections; self._selection = selection; self.available = available; self.close = close
        self.lead = lead(); self.content = content
    }

    public static var full: CGSize { CGSize(width: 1000, height: 700) }
    /// The host window takes precedence over the ideal panel size.
    public static func size(in window: CGSize?) -> CGSize {
        guard let window else { return full }
        return CGSize(width: min(full.width, max(0, window.width - 48)),
                      height: min(full.height, max(0, window.height - 28)))
    }

    public var body: some View {
        let size = Self.size(in: available)
        VStack(spacing: 0) {
            HStack {
                Text("Settings").font(SystemsDesign.titleFont).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: close) { Label("Close", systemImage: "xmark") }
                    .labelStyle(.iconOnly).buttonStyle(.quiet)
                    .keyboardShortcut(.cancelAction).help("Close (Esc)")
            }
            .padding(.horizontal, ControlMetrics.panelPadding).frame(height: 50)
            SystemsHairline()
            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        lead
                        ForEach(sections) { section in
                            if let title = section.title {
                                Text(title).font(SystemsDesign.captionFont.weight(.medium)).foregroundStyle(.secondary)
                                    .accessibilityAddTraits(.isHeader)
                                    .padding(.leading, 8).padding(.top, 8).padding(.bottom, 2)
                            }
                            ForEach(section.panes, id: \.self) { pane in
                                WorkspaceRow(title: pane.title, symbol: pane.symbol, count: nil, selected: pane == selection) { selection = pane }
                                    .accessibilityIdentifier("settings.pane." + pane.identifier)
                            }
                        }
                    }
                    .padding(8)
                }
                .scrollIndicators(.never)
                .frame(width: size.width < 760 ? 170 : 210)
                .background(SystemsDesign.cardBackground)
                Rectangle().fill(SystemsDesign.cardOutline).frame(width: 1)
                content(selection).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(SystemsDesign.raisedBackground)
        .clipShape(RoundedRectangle(cornerRadius: SystemsDesign.panelRadius, style: .continuous))
        .background {
            if !embedded { ClosesOnOutsideClick(close: close) }
        }
    }
}

public extension SettingsPanelShell where Lead == EmptyView {
    init(sections: [SettingsPanelSection<Pane>], selection: Binding<Pane>, available: CGSize?, close: @escaping () -> Void,
         @ViewBuilder content: @escaping (Pane) -> Content) {
        self.init(sections: sections, selection: selection, available: available, close: close, lead: { EmptyView() }, content: content)
    }
}

/// Closes a sheet when the window it sits on is clicked (a sheet alone ignores that).
/// A sheet opened from this one keeps it open.
public struct ClosesOnOutsideClick: NSViewRepresentable {
    let close: () -> Void
    public init(close: @escaping () -> Void) { self.close = close }
    public func makeNSView(context: Context) -> Watcher { Watcher(close: close) }
    public func updateNSView(_ view: Watcher, context: Context) { view.close = close }

    public final class Watcher: NSView {
        var close: () -> Void
        private var monitor: Any?
        init(close: @escaping () -> Void) { self.close = close; super.init(frame: .zero) }
        required init?(coder: NSCoder) { fatalError() }

        override public func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                if let self, let sheet = self.window, sheet.attachedSheet == nil, let parent = sheet.sheetParent, event.window === parent { self.close() }
                return event
            }
        }
    }
}

/// What's New: the newest release first, each its day with the version on the right, then
/// its notes under NEW, IMPROVED, FIXED and TO TRY, in plain language. `component` is the
/// app's key in each note's versions ("macos").
public struct WhatsNewView: View {
    let notes: WhatsNew?
    let component: String
    let product: String
    let available: CGSize?
    let close: () -> Void

    public init(notes: WhatsNew?, component: String, product: String, available: CGSize?, close: @escaping () -> Void) {
        self.notes = notes; self.component = component; self.product = product; self.available = available; self.close = close
    }

    private var releases: [WhatsNew.Release] { notes?.releases(for: component) ?? [] }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                // A panel's title, the same as Settings' and a sheet's.
                Text("What’s new").font(SystemsDesign.titleFont).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: close) { Label("Close", systemImage: "xmark") }
                    .labelStyle(.iconOnly).buttonStyle(.quiet)
                    .keyboardShortcut(.cancelAction)
                    .help("Close (Esc)")
            }
            .padding(.horizontal, 32).padding(.top, 24).padding(.bottom, 8)
            if releases.isEmpty {
                PageStatus(kind: .empty, title: "No release notes in this build",
                           detail: "Each release of \(product) carries notes on what changed and what to try.", symbol: "sparkles")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(releases.enumerated()), id: \.element.id) { index, release in
                            if index > 0 { Divider().padding(.vertical, 24) }
                            WhatsNewRelease(release: release)
                        }
                    }
                    .padding(.horizontal, 32).padding(.top, 16).padding(.bottom, 32)
                }
                .scrollIndicators(.visible, axes: .vertical)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(SystemsDesign.raisedBackground)
    }

    /// 600 × 700 when it fits, else the window less a margin.
    private var size: CGSize {
        guard let available else { return CGSize(width: 600, height: 700) }
        return CGSize(width: min(600, max(available.width - 80, 420)), height: min(700, max(available.height - 80, 360)))
    }
}

private struct WhatsNewRelease: View {
    let release: WhatsNew.Release

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(day).font(SystemsDesign.cardTitleFont)
                Spacer()
                Text(release.version ?? "Not yet released")
                    .font(SystemsDesign.captionFont.monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, DesignTokens.Space.row).padding(.vertical, DesignTokens.Space.tight)
                    .background(Capsule().fill(SystemsDesign.trackFill))
                    .help(release.titles.joined(separator: "\n"))
            }
            section("New", release.new)
            section("Improved", release.improved)
            section("Fixed", release.fixed)
            section("To try", release.toTry)
        }
        .textSelection(.enabled)
    }

    /// "November 24, 2026".
    private var day: String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        return format.date(from: release.date)?.formatted(.dateTime.month(.wide).day().year()) ?? release.date
    }

    @ViewBuilder private func section(_ title: String, _ items: [String]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold)).tracking(0.6)
                    .foregroundStyle(.secondary)
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(.secondary)
                        HoverLinkText(Self.inline(item)).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.body)
                }
            }
        }
    }

    /// A bullet's `code`, **bold** and *italic*, as Markdown inline styles.
    static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
#endif

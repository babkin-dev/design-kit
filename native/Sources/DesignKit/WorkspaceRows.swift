#if os(macOS)
import SwiftUI

/// The section, note, identity and row shapes the person and agent pages share.
/// A section is a card whose first row is its title, a quiet count and its action
/// on the right (docs/research/design-system.md); rows have a symbol on a plain
/// circle, the title over a caption, and a switch or one ⋯ menu on the right.
@MainActor public enum WorkspaceRows {
    public static let identitySize: CGFloat = 64
    public static let markSize: CGFloat = 32

    /// Who the page is about: an avatar or symbol, the name, and one line of facts.
    public static func identity<Mark: View>(name: String, detail: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 16) {
            mark()
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(SystemsDesign.paneTitleFont).textSelection(.enabled)
                Text(detail).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
    /// An agent's mark: its folder symbol on the plain circle a person's initials use.
    public static func symbolMark(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.title2).foregroundStyle(.secondary)
            .frame(width: identitySize, height: identitySize)
            .background(Circle().fill(SystemsDesign.hoverFill))
            .accessibilityHidden(true)
    }
    public static func section<Content: View>(_ title: String, symbol: String, count: Int? = nil, @ViewBuilder content: () -> Content) -> some View {
        section(title, symbol: symbol, count: count, action: EmptyView(), content: content)
    }
    public static func section<Action: View, Content: View>(_ title: String, symbol: String, count: Int? = nil, figure: String? = nil, action: Action, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(SystemsDesign.cardTitleFont).accessibilityAddTraits(.isHeader)
                if let count, count > 1 { Text("\(count)").font(SystemsDesign.captionFont).foregroundStyle(.secondary) }
                if let figure { Text(figure).font(SystemsDesign.captionFont.monospacedDigit()).foregroundStyle(.secondary) }
                Spacer(minLength: SystemsDesign.itemGap)
                action.buttonStyle(.quiet)
            }
            VStack(alignment: .leading, spacing: SystemsDesign.itemGap) { content() }
        }
        .padding(SystemsDesign.cardPadding)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .systemsCard()
    }
    public static var divider: some View { Rectangle().fill(SystemsDesign.cardOutline).frame(height: 1).padding(.leading, markSize + SystemsDesign.itemGap) }
    public static func note(_ text: String) -> some View {
        Text(text).font(SystemsDesign.captionFont).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
    /// A row's actions in one borderless ⋯ menu.
    public static func actions<Items: View>(_ subject: String, @ViewBuilder items: () -> Items) -> some View {
        Menu { items() } label: { Label("Actions for \(subject)", systemImage: "ellipsis.circle") }
            .labelStyle(.iconOnly).menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .help("Actions for \(subject)")
    }
    /// The plain ⋯ an actions menu shows as its label, on a square click area: a page's at the full
    /// target, a row's beside other controls at `DesignTokens.Size.rowAction`.
    public static func moreSymbol(side: CGFloat = DesignTokens.Size.target) -> some View {
        Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: side, height: side).contentShape(Rectangle())
    }
    /// Work under way where a row or a line would be: a small spinner and what is happening.
    public static func working(_ text: String) -> some View {
        HStack(spacing: DesignTokens.Space.row) {
            ProgressView().controlSize(.small)
            Text(text).foregroundStyle(.secondary)
        }
    }
    /// A row whose one action is a switch: the title says what, the caption its effect in a few
    /// words, and the full consequence waits in the tooltip.
    public static func switchRow(symbol: String, title: String, caption: String, isOn: Binding<Bool>, disabled: Bool, help: String) -> some View {
        row(symbol: symbol, title: title, caption: caption, dimmed: false) {
            Toggle(title, isOn: isOn)
                .toggleStyle(.accentSwitch).labelsHidden()
                .disabled(disabled)
                .help(help)
        }
        .help(help)
    }
    /// One row like an Account Center row: a symbol on a plain circle, its title over a caption, and its actions on the right.
    public static func row<Action: View>(symbol: String, title: String, caption: String, dimmed: Bool = false, attention: Bool = false, captionLines: Int = 1, @ViewBuilder action: () -> Action) -> some View {
        HStack(spacing: SystemsDesign.itemGap) {
            Image(systemName: symbol).foregroundStyle(attention ? AnyShapeStyle(SystemsDesign.warning) : AnyShapeStyle(.secondary))
                .frame(width: markSize, height: markSize)
                .background(Circle().fill(SystemsDesign.hoverFill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                Text(title).font(SystemsDesign.rowTitleFont).foregroundStyle(dimmed ? .secondary : .primary).lineLimit(1)
                Text(caption).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(captionLines).fixedSize(horizontal: false, vertical: true).help(caption)
            }
            Spacer(minLength: SystemsDesign.itemGap)
            HStack(spacing: SystemsDesign.rowGap) { action() }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .contain)
    }
}
#endif

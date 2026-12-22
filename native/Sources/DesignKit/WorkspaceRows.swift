#if os(macOS)
import SwiftUI

/// The section, note, identity and row shapes used on detail pages.
/// A section is a card whose first row is its title, a quiet count and its action
/// on the right (docs/project.md); rows have a symbol on a plain
/// circle, the title over a caption, and a switch or one ⋯ menu on the right.
@MainActor public enum WorkspaceRows {
    public static let identitySize: CGFloat = 64
    public static let markSize: CGFloat = 32

    /// Who the page is about: an avatar or symbol, the name, and one line of facts.
    public static func identity<Mark: View>(name: String, detail: String, @ViewBuilder mark: () -> Mark) -> some View {
        let built = mark()
        return ThemeReader { theme in
            HStack(spacing: 16) {
                built
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(theme.type.paneTitleFont).textSelection(.enabled)
                    Text(detail).foregroundStyle(theme.secondaryStyle)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
    /// A symbol occupies the same circle as an avatar.
    public static func symbolMark(_ symbol: String) -> some View {
        ThemeReader { theme in
            Image(systemName: symbol).font(.title2).foregroundStyle(theme.secondaryStyle)
                .frame(width: identitySize, height: identitySize)
                .background(Circle().fill(theme.colors.hoverFill))
                .accessibilityHidden(true)
        }
    }
    public static func section<Content: View>(_ title: String, symbol: String, count: Int? = nil, @ViewBuilder content: () -> Content) -> some View {
        section(title, symbol: symbol, count: count, action: EmptyView(), content: content)
    }
    public static func section<Action: View, Content: View>(_ title: String, symbol: String, count: Int? = nil, figure: String? = nil, action: Action, @ViewBuilder content: () -> Content) -> some View {
        let built = content()
        return ThemeReader { theme in
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if theme.showsSectionSymbols, !symbol.isEmpty {
                        Image(systemName: symbol).foregroundStyle(theme.secondaryStyle).accessibilityHidden(true)
                    }
                    Text(title).font(theme.type.cardTitleFont).accessibilityAddTraits(.isHeader)
                    if let count, count > 1 { Text("\(count)").font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle) }
                    if let figure { Text(figure).font(theme.type.captionFont.monospacedDigit()).foregroundStyle(theme.secondaryStyle) }
                    Spacer(minLength: theme.metrics.itemGap)
                    action.buttonStyle(.quiet)
                }
                VStack(alignment: .leading, spacing: theme.metrics.itemGap) { built }
            }
            .padding(theme.metrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .systemsCard()
        }
    }
    public static var divider: some View {
        ThemeReader { theme in SystemsHairline().padding(.leading, markSize + theme.metrics.itemGap) }
    }
    public static func note(_ text: String) -> some View {
        ThemeReader { theme in
            Text(text).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle).fixedSize(horizontal: false, vertical: true)
        }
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
    /// A detail row with a symbol on a plain circle, its title over a caption, and its actions on the right.
    public static func row<Action: View>(symbol: String, title: String, caption: String, dimmed: Bool = false, attention: Bool = false, captionLines: Int = 1, @ViewBuilder action: () -> Action) -> some View {
        let built = action()
        return ThemeReader { theme in
            HStack(spacing: theme.metrics.itemGap) {
                Image(systemName: symbol).foregroundStyle(attention ? AnyShapeStyle(theme.colors.warning) : theme.secondaryStyle)
                    .frame(width: markSize, height: markSize)
                    .background(Circle().fill(theme.colors.hoverFill))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SystemsDesign.titleCaptionGap) {
                    Text(title).font(theme.type.rowTitleFont).foregroundStyle(dimmed ? theme.colors.secondary ?? Color.secondary : theme.colors.primary ?? Color.primary).lineLimit(1)
                    Text(caption).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle).lineLimit(captionLines).fixedSize(horizontal: false, vertical: true).help(caption)
                }
                Spacer(minLength: theme.metrics.itemGap)
                HStack(spacing: theme.metrics.rowGap) { built }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .contain)
        }
    }
}
#endif

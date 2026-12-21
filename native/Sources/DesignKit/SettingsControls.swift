#if os(macOS)
import SwiftUI

/// A Settings pane: its name with one optional control on the right, then its
/// groups of rows, each group in a faint well, scrolling.
public struct SettingsPage<Accessory: View, Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    public init(title: String, subtitle: String? = nil, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.accessory = accessory()
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.row) {
                    Text(title).font(SystemsDesign.paneTitleFont).accessibilityAddTraits(.isHeader)
                    if let subtitle, !subtitle.isEmpty { Text(subtitle).font(SystemsDesign.captionFont).foregroundStyle(.secondary) }
                    Spacer()
                    accessory.buttonStyle(.quiet)
                }
                .padding(.bottom, DesignTokens.Space.tight)
                content
            }
            .padding(.horizontal, DesignTokens.Space.section).padding(.top, DesignTokens.Space.page).padding(.bottom, DesignTokens.Space.section)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}

extension SettingsPage where Accessory == EmptyView {
    public init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, subtitle: subtitle, accessory: { EmptyView() }, content: content)
    }
}

/// Rows about one thing in a faint well (the same group a sheet's form uses), under a
/// quiet heading, with an optional closing note.
public struct SettingsGroup<Content: View>: View {
    let title: String
    var footer: String?
    @ViewBuilder var content: Content

    public init(title: String, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    public var body: some View {
        let well = RoundedRectangle(cornerRadius: SystemsDesign.cardRadius, style: .continuous)
        VStack(alignment: .leading, spacing: DesignTokens.Space.row) {
            Text(title).font(SystemsDesign.figureLabelFont).foregroundStyle(.secondary)
                .padding(.horizontal, DesignTokens.Space.tight).padding(.top, DesignTokens.Space.page).accessibilityAddTraits(.isHeader)
            // Each row draws a hairline above itself; the first one is clipped away.
            VStack(spacing: 0) { content }
                .padding(.horizontal, DesignTokens.Space.item)
                .padding(.top, -1)
                .background(SystemsDesign.well)
                .clipShape(well)
                .overlay { well.strokeBorder(SystemsDesign.cardOutline, lineWidth: 1) }
            if let footer { Text(footer).font(SystemsDesign.captionFont).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, DesignTokens.Space.tight) }
        }
    }
}

/// One setting: what it is and, quietly, what it does on the left; its one control
/// on the right; a hairline above (the group hides the first).
public struct SettingsRow<Label: View, Control: View>: View {
    @ViewBuilder var label: Label
    @ViewBuilder var control: Control

    public init(@ViewBuilder label: () -> Label, @ViewBuilder control: () -> Control) {
        self.label = label()
        self.control = control()
    }

    public var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(SystemsDesign.cardOutline).frame(height: 1)
            HStack(alignment: .center, spacing: DesignTokens.Space.item) {
                // The words keep their room; a control that can shrink (a field) gives way first.
                VStack(alignment: .leading, spacing: DesignTokens.Space.tight) { label }.layoutPriority(1)
                Spacer(minLength: DesignTokens.Space.item)
                // A row's button is quiet and its menus neutral; an on/off setting is the blue switch.
                control.buttonStyle(.quiet).toggleStyle(.accentSwitch).plainMenuSymbols()
            }
            .padding(.vertical, DesignTokens.Space.row)
            .frame(minHeight: 42)
        }
    }
}

/// A row's usual words: its name over one line or two of what it does.
public struct SettingsRowText: View {
    let title: String
    let detail: String?

    public init(title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    public var body: some View {
        Text(title).font(SystemsDesign.bodyFont)
        if let detail { Text(detail).font(SystemsDesign.captionFont).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
    }
}

extension SettingsRow where Label == SettingsRowText {
    public init(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) {
        self.init(label: { SettingsRowText(title: title, detail: detail) }, control: control)
    }
}
public extension SettingsRow where Label == SettingsRowText, Control == Text {
    init(_ title: String, value: String) {
        self.init(title) { Text(value).foregroundStyle(.secondary) }
    }
}

/// Several things on a row's right side (a value, a spinner, a field, its buttons), one tight gap apart.
public struct SettingsRowControls<Content: View>: View {
    @ViewBuilder var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.row) { content }
    }
}

public extension View {
    /// Words or a status under a settings group that the group's text footer cannot hold (a problem, a
    /// command to copy): caption size, wrapping, in line with the group's heading.
    func settingsNote() -> some View {
        font(SystemsDesign.captionFont)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, DesignTokens.Space.tight)
    }
}
#endif

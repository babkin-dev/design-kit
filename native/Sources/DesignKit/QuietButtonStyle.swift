import SwiftUI

#if os(macOS)
private struct NeutralActionsKey: EnvironmentKey {
    /// Filled actions are neutral unless a window asks for the accent: blue is for switches,
    /// links and today markers (rules/primitives/sheet.md).
    static let defaultValue = true
}

extension EnvironmentValues {
    var neutralActions: Bool {
        get { self[NeutralActionsKey.self] }
        set { self[NeutralActionsKey.self] = newValue }
    }
}

public extension View {
    /// Filled actions use the adaptive neutral pair (the default). Pass `false` for a window
    /// whose one main action should carry the accent blue.
    func neutralProminentActions(_ enabled: Bool = true) -> some View {
        environment(\.neutralActions, enabled)
    }
}

/// A card or sheet has one filled action. Secondary actions gain a fill on hover.
public struct QuietButtonStyle: ButtonStyle {
    public enum Kind: Sendable { case quiet, prominent, destructive }
    var kind: Kind
    var large: Bool

    public init(_ kind: Kind = .quiet, large: Bool = false) {
        self.kind = kind
        self.large = large
    }

    public func makeBody(configuration: Configuration) -> some View {
        QuietButtonBody(configuration: configuration, kind: kind, large: large)
    }
}

public extension ButtonStyle where Self == QuietButtonStyle {
    /// Borderless until hovered: a card's Show All, a title row's menu, a row's Reconnect….
    static var quiet: QuietButtonStyle { QuietButtonStyle() }
    /// The one filled action of a sheet or card (Add, Save, Join).
    static var prominentAction: QuietButtonStyle { QuietButtonStyle(.prominent, large: true) }
    /// A sheet footer's Cancel or a page's secondary action at the filled action's size.
    static var quietAction: QuietButtonStyle { QuietButtonStyle(.quiet, large: true) }
}

/// Two sizes, one shape: a small quiet button inside a card's title row (24 pt) and a footer
/// action (28 pt, the Mac target). Both use the control radius, so they line up side by side.
private struct QuietButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: QuietButtonStyle.Kind
    let large: Bool
    @Environment(\.neutralActions) private var neutral
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SystemsDesign.controlRadius, style: .continuous)
        configuration.label
            .font(.system(size: large ? DesignTokens.FontSize.body : DesignTokens.FontSize.caption, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, large ? DesignTokens.Space.item - DesignTokens.Space.hairline : DesignTokens.Space.row)
            .frame(minHeight: large ? ControlMetrics.target : ControlMetrics.smallTarget)
            .background(shape.fill(background))
            .contentShape(shape)
            .opacity(enabled ? 1 : SystemsDesign.disabledOpacity)
            .onHover { hovering = $0 }
            .animation(DesignMotion.respecting(reduceMotion, DesignMotion.hover), value: hovering)
    }

    private var foreground: Color {
        switch kind {
        case .prominent: neutral ? SystemsDesign.onNeutral : SystemsDesign.onControl
        case .destructive: SystemsDesign.failed
        case .quiet: hovering ? .primary : .secondary
        }
    }

    private var background: Color {
        switch kind {
        case .prominent:
            let fill = neutral ? SystemsDesign.neutralTint : SystemsDesign.control
            return configuration.isPressed ? fill.opacity(0.75) : (hovering ? fill.opacity(0.88) : fill)
        case .quiet, .destructive:
            return configuration.isPressed ? SystemsDesign.selectedFill : (hovering ? SystemsDesign.hoverFill : .clear)
        }
    }
}
#endif

/// The one place the accent blue reaches a stock control: an on/off switch. Every other
/// control takes the window's neutral tint (rules/README.md).
public struct AccentSwitchToggleStyle: ToggleStyle {
    #if os(macOS)
    @Environment(\.controlActiveState) private var active
    @Environment(\.isEnabled) private var enabled
    #endif

    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration).toggleStyle(.switch).tint(SystemsDesign.control)
            #if os(macOS)
            .overlay(alignment: .trailing) {
                // Preserve the on color when AppKit desaturates an inactive window.
                // The native control still handles input, focus and accessibility.
                if active == .inactive && enabled && configuration.isOn {
                    Capsule().fill(SystemsDesign.control)
                        .aspectRatio(2.25, contentMode: .fit)
                        .frame(maxHeight: DesignTokens.Size.rowAction)
                        .overlay(alignment: .trailing) {
                            Capsule().fill(.white).aspectRatio(1.55, contentMode: .fit)
                                .padding(DesignTokens.Space.hairline)
                        }
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }
}

public extension ToggleStyle where Self == AccentSwitchToggleStyle {
    /// A switch in the accent blue, inside a window whose tint is neutral.
    static var accentSwitch: AccentSwitchToggleStyle { AccentSwitchToggleStyle() }
}

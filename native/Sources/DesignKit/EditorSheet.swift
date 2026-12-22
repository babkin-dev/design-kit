#if os(macOS)
import SwiftUI

/// The shared Mac create and edit surface (rules/primitives/sheet.md). The caller owns field values and saves.
///
/// Layout: the title, the scrolling form and the action footer each get their own space in one
/// column, so the last field never sits under Cancel and Save, at any window height. The footer
/// also holds the one problem line (an invalid value, a failed save), so the reason is always in
/// view beside the button that retries it. Esc cancels, ⌘Return confirms; while `saving`, neither
/// can run twice and the sheet cannot be dismissed.
public struct EditorSheet<Fields: View>: View {
    @Environment(\.kitTheme) private var theme
    private let title: String
    private let confirmation: String
    private let canConfirm: Bool
    private let cancellation: String?
    private let confirmationID: String?
    private let usesForm: Bool
    private let canCancel: Bool
    private let height: CGFloat?
    private let problem: String?
    private let saving: Bool
    private let cancel: () -> Void
    private let confirm: () -> Void
    private let fields: Fields
    /// The title, two form rows and the footer stay in view however short the window.
    private static var minHeight: CGFloat { 260 }

    /// `problem`: why the last confirm did not go through, shown in the footer until it changes.
    /// `saving`: the confirm is in flight; buttons and dismissal wait for it.
    public init(_ title: String, confirmation: String, canConfirm: Bool, height: CGFloat? = nil,
                cancellation: String? = "Cancel", canCancel: Bool = true, problem: String? = nil, saving: Bool = false,
                confirmationID: String? = nil, usesForm: Bool = true,
                cancel: @escaping () -> Void, confirm: @escaping () -> Void, @ViewBuilder fields: () -> Fields) {
        self.confirmationID = confirmationID
        self.usesForm = usesForm
        self.title = title
        self.confirmation = confirmation
        self.canConfirm = canConfirm
        self.cancellation = cancellation
        self.canCancel = canCancel
        self.height = height
        self.problem = problem
        self.saving = saving
        self.cancel = cancel
        self.confirm = confirm
        self.fields = fields()
    }

    public var body: some View {
        // No NavigationStack: its toolbar left an empty band above the title.
        VStack(spacing: 0) {
            HStack {
                Text(title).font(theme.type.titleFont).accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.horizontal, ControlMetrics.panelPadding).padding(.top, theme.metrics.itemGap)
            .padding(.bottom, DesignTokens.Space.tight)

            // The form scrolls inside its own region, which ends where the footer starts
            // (a safe-area inset let the last rows and the error slide under the footer).
            if usesForm {
                Form { fields }
                    .formStyle(.grouped)
                    .scrollContentBackground(.hidden)
                    .frame(maxHeight: .infinity)
            } else {
                fields
            }

            VStack(spacing: 0) {
                SystemsHairline()
                HStack(spacing: theme.metrics.rowGap) {
                    if let problem {
                        StatusLabel(problem: problem)
                            .font(theme.type.captionFont)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: theme.metrics.itemGap)
                    if let cancellation {
                        Button(cancellation, action: cancel).keyboardShortcut(.cancelAction).disabled(!canCancel || saving)
                            .buttonStyle(.quietAction)
                    }
                    Button(confirmation, action: confirm)
                        .modifier(ConfirmationIdentifier(identifier: confirmationID))
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!canConfirm || saving)
                        .help(confirmation + " (⌘Return)")
                        .buttonStyle(.prominentAction)
                }
                .padding(.horizontal, ControlMetrics.panelPadding).padding(.vertical, theme.metrics.itemGap)
            }
        }
        // A sheet keeps a title-bar's height of safe area at its top; the raised colour fills it,
        // so no lighter band sits above the title.
        .modifier(PageToolbarEdge())
        .background(theme.colors.raisedBackground.ignoresSafeArea())
        .frame(width: DesignTokens.Size.sheetWidth, height: height)
        .frame(minHeight: Self.minHeight, maxHeight: DesignTokens.Size.sheetMaxHeight)
        .presentationBackground(theme.colors.raisedBackground)
        .onExitCommand {
            if !saving && canCancel { cancel() }
        }
        .interactiveDismissDisabled(saving)
        .tint(theme.colors.neutralTint)
    }
}
private struct ConfirmationIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier { content.accessibilityIdentifier(identifier) }
        else { content }
    }
}

private struct FieldBorder: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.kitTheme) private var theme

    var body: some View {
        let strong = theme.colors.increasedContrastOutline ?? DesignColour.adaptive(DesignTokens.Colour.lineField)
        RoundedRectangle(cornerRadius: theme.metrics.controlRadius)
            .strokeBorder(contrast == .increased ? strong : theme.colors.fieldOutline)
            .allowsHitTesting(false)
    }
}

public extension View {
    /// A standalone input needs a visible boundary outside a Form row.
    func workspaceField() -> some View {
        ThemeReader { theme in
            self.textFieldStyle(.plain)
                .padding(.horizontal, theme.metrics.rowGap)
                .frame(minHeight: theme.metrics.minimumTarget)
                .background(theme.colors.well, in: RoundedRectangle(cornerRadius: theme.metrics.controlRadius))
                .overlay { FieldBorder() }
        }
    }
}
#endif

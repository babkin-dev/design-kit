import SwiftUI

/// A field keeps its label and validation message together. Validation belongs to the caller.
public struct FieldGroup<Control: View>: View {
    @Environment(\.kitTheme) private var theme
    private let title: String
    private let hint: String?
    private let problem: String?
    private let control: Control

    public init(_ title: String, hint: String? = nil, problem: String? = nil,
                @ViewBuilder control: () -> Control) {
        self.title = title
        self.hint = hint
        self.problem = problem
        self.control = control()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.metrics.rowGap) {
            Text(title).font(theme.type.rowTitleFont).accessibilityHidden(true)
            control.accessibilityLabel(title)
            if let problem {
                StatusLabel(problem: problem)
            } else if let hint {
                Text(hint).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// The host owns the task, cancellation, and error text. The view never starts work on appearance.
public struct ActionButton<Label: View>: View {
    @Environment(\.kitTheme) private var theme
    private let working: Bool
    private let progressLabel: String
    private let role: ButtonRole?
    private let action: () -> Void
    private let label: Label

    public init(working: Bool, progressLabel: String, role: ButtonRole? = nil,
                action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.working = working
        self.progressLabel = progressLabel
        self.role = role
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: theme.metrics.rowGap) {
                if working { ProgressView().controlSize(.small).accessibilityHidden(true) }
                label
            }
        }
        .disabled(working)
        .accessibilityValue(working ? progressLabel : "")
    }
}

#if os(macOS)
import SwiftUI

/// Edit a replacement without giving the view access to the stored value.
/// The host performs validation and storage and returns a message on failure.
public struct SettingsSecretField: View {
    @Environment(\.kitTheme) private var theme
    private let title: String
    private let hasValue: Bool
    private let prompt: String
    private let removalMessage: String
    @Binding private var requestFocus: Bool
    private let save: @MainActor (String) async -> String?
    private let remove: @MainActor () async -> String?
    @State private var editing = false
    @State private var confirming = false
    @State private var text = ""
    @State private var saving = false
    @State private var problem: String?
    @FocusState private var focused: Bool

    public init(_ title: String, hasValue: Bool, prompt: String, removalMessage: String,
                requestFocus: Binding<Bool> = .constant(false),
                save: @escaping @MainActor (String) async -> String?, remove: @escaping () -> Void) {
        self.init(title, hasValue: hasValue, prompt: prompt, removalMessage: removalMessage,
                  requestFocus: requestFocus, save: save, removeWithResult: { remove(); return nil })
    }

    public init(_ title: String, hasValue: Bool, prompt: String, removalMessage: String,
                requestFocus: Binding<Bool> = .constant(false),
                save: @escaping @MainActor (String) async -> String?,
                removeWithResult: @escaping @MainActor () async -> String?) {
        self.title = title
        self.hasValue = hasValue
        self.prompt = prompt
        self.removalMessage = removalMessage
        _requestFocus = requestFocus
        self.save = save
        self.remove = removeWithResult
    }

    public var body: some View {
        SettingsRow(title) {
            SettingsRowControls {
                if editing || !hasValue {
                    SecureField(title, text: $text, prompt: Text(prompt))
                        .labelsHidden().frame(idealWidth: 160, maxWidth: 190)
                        .focused($focused).onSubmit(submit)
                        .onAppear { if editing { focused = true } }
                    if saving { ProgressView().controlSize(.small) }
                    if hasValue { Button("Cancel", action: reset) }
                    Button("Save", action: submit).disabled(text.isEmpty)
                } else {
                    if saving { ProgressView().controlSize(.small) }
                    else { Text("Saved").foregroundStyle(theme.secondaryStyle) }
                    Button("Replace…") { editing = true }
                    Button("Remove…") { confirming = true }
                }
            }
            .disabled(saving)
        }
        .buttonStyle(.quiet)
        .confirmationDialog("Remove \(title)?", isPresented: $confirming) {
            Button("Remove", role: .destructive) { perform(remove) }
        } message: { Text(removalMessage) }
        .onChange(of: requestFocus, initial: true) { _, requested in
            if requested {
                editing = true
                focused = true
                requestFocus = false
            }
        }
        if let problem { StatusLabel(problem: problem).settingsNote() }
    }

    private func reset() {
        editing = false
        text = ""
        problem = nil
    }
    private func submit() {
        let value = text
        guard !value.isEmpty else { return }
        perform { await save(value) }
    }

    private func perform(_ operation: @escaping @MainActor () async -> String?) {
        guard !saving else { return }
        saving = true
        problem = nil
        Task {
            problem = await operation()
            saving = false
            if problem == nil { reset() }
        }
    }
}

/// A preference, manual action and reported values share one group.
/// The host supplies display labels and stable row identifiers.
public struct SettingsAutomationGroup: View {
    @Environment(\.kitTheme) private var theme
    public struct Item: Identifiable, Equatable, Sendable {
        public let id: String
        public let title: String
        public let detail: String?
        public let value: String

        public init(id: String, title: String, detail: String? = nil, value: String) {
            self.id = id
            self.title = title
            self.detail = detail
            self.value = value
        }
    }

    private let title: String
    private let label: String
    @Binding private var automatic: Bool
    private let allowed: Bool
    private let status: String
    private let actionLabel: String
    private let actionTitle: String
    private let canRun: Bool
    private let items: [Item]
    private let action: () -> Void

    public init(_ title: String, label: String, automatic: Binding<Bool>, allowed: Bool,
                status: String, actionLabel: String, actionTitle: String, canRun: Bool,
                items: [Item], action: @escaping () -> Void) {
        self.title = title
        self.label = label
        _automatic = automatic
        self.allowed = allowed
        self.status = status
        self.actionLabel = actionLabel
        self.actionTitle = actionTitle
        self.canRun = canRun
        self.items = items
        self.action = action
    }

    public var body: some View {
        SettingsGroup(title: title) {
            SettingsRow(label) {
                Toggle(label, isOn: $automatic).labelsHidden().toggleStyle(.accentSwitch)
                    .disabled(!allowed && !automatic)
            }
            SettingsRow(actionLabel, detail: status) {
                Button(actionTitle, action: action).fixedSize().disabled(!allowed || !canRun)
            }
            ForEach(items) { item in
                SettingsRow(item.title, detail: item.detail) {
                    Text(item.value).font(theme.type.bodyFont).monospacedDigit()
                        .foregroundStyle(theme.secondaryStyle).fixedSize(horizontal: true, vertical: false)
                }
            }
        }
    }
}

/// A single selection that stays usable with long names and narrow panes.
public struct SettingsTabs<Value: Hashable>: View {
    @Environment(\.kitTheme) private var theme
    private let title: String
    @Binding private var selection: Value
    private let options: [(Value, String)]

    public init(_ title: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.title = title
        _selection = selection
        self.options = options
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            ToolbarSegments(title, selection: $selection, options: options).fixedSize()
            PlainValueMenu(options.first { $0.0 == selection }?.1 ?? title) {
                Picker(title, selection: $selection) {
                    ForEach(options, id: \.0) { key, label in Text(label).tag(key) }
                }
                .pickerStyle(.inline).labelsHidden()
            }
            .accessibilityLabel(title)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, theme.metrics.itemGap)
    }
}
#endif

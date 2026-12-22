import SwiftUI

/// The label receives selection state. The caller owns the binding and presentation.
public struct ChoiceGroup<Value: Hashable, Label: View>: View {
    private let title: String
    private let options: [Value]
    private let name: (Value) -> String
    private let label: (Value, Bool) -> Label
    @Binding private var selection: Value

    public init(_ title: String, selection: Binding<Value>, options: [Value],
                name: @escaping (Value) -> String, @ViewBuilder label: @escaping (Value, Bool) -> Label) {
        self.title = title
        self.options = distinctOptions(options)
        self._selection = selection
        self.name = name
        self.label = label
    }

    private var choices: some View {
        ForEach(options, id: \.self) { value in
            Button { selection = value } label: { label(value, selection == value).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityLabel(name(value))
                .accessibilityAddTraits(selection == value ? .isSelected : [])
        }
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.Space.tight) { choices }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) { choices }
        }
        .accessibilityRepresentation {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { value in Text(name(value)).tag(value) }
            }
        }
    }
}

func distinctOptions<Value: Hashable>(_ options: [Value]) -> [Value] {
    var seen = Set<Value>()
    return options.filter { seen.insert($0).inserted }
}

/// The caller owns both the selected set and the label for each option.
public struct MultiChoiceGroup<Value: Hashable, Label: View>: View {
    @Binding private var selection: Set<Value>
    private let options: [Value]
    private let title: String
    private let name: (Value) -> String
    private let label: (Value, Bool) -> Label

    public init(_ title: String, selection: Binding<Set<Value>>, options: [Value],
                name: @escaping (Value) -> String, @ViewBuilder label: @escaping (Value, Bool) -> Label) {
        self.title = title
        _selection = selection
        self.options = distinctOptions(options)
        self.name = name
        self.label = label
    }

    private var choices: some View {
        ForEach(options, id: \.self) { value in
            let chosen = selection.contains(value)
            Button {
                if selection.remove(value) == nil { selection.insert(value) }
            } label: {
                label(value, chosen).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name(value))
            .accessibilityAddTraits(chosen ? .isSelected : [])
        }
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DesignTokens.Space.tight) { choices }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) { choices }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// A disclosure whose trigger and body can be composed independently.
public struct Reveal<Label: View, Content: View>: View {
    @Environment(\.kitTheme) private var theme
    @Binding private var expanded: Bool
    private let label: (Bool) -> Label
    private let content: () -> Content
    private let title: String

    public init(_ title: String, expanded: Binding<Bool>, @ViewBuilder label: @escaping (Bool) -> Label,
                @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self._expanded = expanded
        self.label = label
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.metrics.rowGap) {
            Button { expanded.toggle() } label: {
                label(expanded)
                    .frame(maxWidth: .infinity, minHeight: theme.metrics.minimumTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(expanded ? Text("Expanded") : Text("Collapsed"))
            if expanded { content() }
        }
    }
}

public enum KitSurface: String, Sendable, CaseIterable {
    case minimal, outline, filled
}

private struct SurfaceStyle: ViewModifier {
    @Environment(\.kitTheme) var theme
    let style: KitSurface
    let selected: Bool
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.radius, style: .continuous)
        content.fontWeight(selected ? .semibold : nil).padding(.horizontal, theme.inset)
            .frame(minHeight: theme.metrics.minimumTarget)
            .background(selected ? theme.colors.selectedFill : style == .filled ? theme.colors.well : .clear, in: shape)
            .overlay { if style == .outline { shape.strokeBorder((theme.colors.secondary ?? Color.secondary).opacity(selected ? 1 : SystemsDesign.dimmedOpacity)) } }
    }
}
public extension View {
    func kitSurface(_ style: KitSurface, selected: Bool = false) -> some View {
        modifier(SurfaceStyle(style: style, selected: selected))
    }
}

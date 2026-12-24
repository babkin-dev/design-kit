# Choosing components

Use the smallest part that handles the interaction you need. You can import the package to add one control without adopting its window layout. The [Swift index](catalog.md) lists the platforms beside each declaration. The [JSON index](catalog.json) carries the same information.

| Goal | Start with | The host supplies |
|---|---|---|
| Select one item or a set | [ChoiceGroup and MultiChoiceGroup](../native/Sources/DesignKit/Primitives.swift) | A binding, stable options, accessible names and a label builder |
| Expand a section | [Reveal](../native/Sources/DesignKit/Primitives.swift) | Expanded state, trigger and content |
| Explain invalid input or disable a pending action | [FieldGroup and ActionButton](../native/Sources/DesignKit/FormControls.swift) | A control, validation text or task state and callback |
| Show progress or a trend | [MetricGrid, MetricCard and MetricRow](../rules/primitives/metrics.md) | Formatted readings and optional fractions |
| Show a compact summary | [FactStrip, CardSection and BaselineRow](../rules/primitives/figures.md) | Units, comparison text, headers and actions |
| Compare series or parts of a total | [DotBars, BarList, Sparkline and ProportionBar](../rules/primitives/charts.md) | Order, labels, values and accessible descriptions |
| Show a state in context | [StatusLabel and WarningMark](../rules/primitives/figures.md) | The meaning, severity and words |
| Build a desktop search or date toolbar | [SearchChooser and DayNavigator](../rules/primitives/choosers.md) | Search results, selection and calendar |
| Fill a field from a searchable set | [SuggestionField](../rules/primitives/choosers.md) | The text, matching candidates and what a choice does |
| Build a desktop preferences panel | [SettingsPanelShell, SettingsPage and SettingsRow](../rules/primitives/app-frame.md) | Panes, bindings, validation and actions |
| Navigate a desktop workspace | [WorkspaceSidebarFrame, WorkspaceHeading and WorkspaceBackButton](../rules/primitives/app-frame.md) | Routes, navigation history and persistence |
| Edit formatted text | [MarkdownText and MarkdownEditor](../rules/primitives/formatted-text.md) | Documents, links and mention candidates |
| Show update state on a Mac | [WorkspaceUpdateProgress and SidebarUpdateCard](../rules/primitives/app-frame.md) | Verified status, progress events and callbacks |

## One interaction, different labels

Give each option a unique identity. The single-choice control exposes a picker to assistive technologies. The multiple-choice control exposes individually selectable buttons. Both wrap into a vertical list when space is tight. Choose a checkmark or another visible cue alongside color.

```swift
import DesignKit
import SwiftUI

struct Filters: View {
    @State private var selection: Set<String> = []

    var body: some View {
        MultiChoiceGroup("Format", selection: $selection, options: ["Print", "Audio"], name: { $0 }) { option, on in
            Label(option, systemImage: on ? "checkmark.circle.fill" : "circle")
                .kitSurface(.outline, selected: on)
        }
        .kitThemeOverride { $0.metrics.controlRadius = 6 }
    }
}
```

## Validation and pending work

A `FieldGroup` pairs a control with its visible title and shows a problem in place of the hint. A pending `ActionButton` keeps its label and announces the progress text. The app owns the operation and guards against duplicate requests. Use a native button style or a style of your own.

```swift
struct NameEditor: View {
    @Binding var name: String
    let saving: Bool
    let save: () -> Void

    var body: some View {
        VStack {
            FieldGroup("Title", hint: "Choose a short name", problem: name.isEmpty ? "Enter a title" : nil) {
                TextField("Title", text: $name).labelsHidden()
            }
            ActionButton(working: saving, progressLabel: "Saving", action: save) { Text("Save") }
                .disabled(name.isEmpty)
        }
    }
}
```

## Select a style

Use the [theme guide](../rules/primitives/styles.md) to change one subtree. Test both appearances, long labels, keyboard focus, the disabled state and increased contrast. Supply accessible names for icons. Put business rules and storage in the host. Use fictional values in contributions.

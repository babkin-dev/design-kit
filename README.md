# DesignKit

A SwiftUI component library for macOS and iOS. Build a settings panel, a record list or a searchable menu from native controls. Keep keyboard behavior and accessibility when you change their appearance.

Swift 6 · macOS 14+ · iOS 17+ · [MIT](LICENSE)

[Mac preview](docs/preview.md) · [Browse Swift API](docs/catalog.md) · [JSON catalog](docs/catalog.json) · [Agent guide](llms.txt) · [Contribute](CONTRIBUTING.md)

## Find a component

[Component guide](docs/components.md) · [Migration from 0.2.0](docs/migration.md)

Version 1.0 adds local themes and moves storage, update decisions and interpretation of readings into your app. Read the migration guide before upgrading from 0.2.0.

| I need to | Start here |
|---|---|
| Show field errors or a pending action | [FieldGroup and ActionButton](native/Sources/DesignKit/FormControls.swift) |
| Compare readings or progress | [MetricGrid and MetricCard](rules/primitives/metrics.md) |
| Organize preferences | [SettingsPage and SettingsGroup](native/Sources/DesignKit/SettingsControls.swift) |
| Search a long menu | [SearchChooser](native/Sources/DesignKit/SearchChooser.swift) |
| Style a choice or disclosure | [ChoiceGroup, MultiChoiceGroup, Reveal and KitSurface](native/Sources/DesignKit/Primitives.swift) |
| Lay out a Mac sidebar and detail page | [App frame](rules/primitives/app-frame.md) |
| Select and edit records | [Record lists](rules/primitives/record-list.md) |
| Handle rich text, links and paste | [Formatted text](rules/primitives/formatted-text.md) |
| Plot measurements in a small space | [Charts](rules/primitives/charts.md) |
| Adapt spacing and colors to my app | [Theme rules](rules/primitives/styles.md) and [design tokens](tokens/tokens.json) |

## Install with Swift Package Manager

In Xcode, choose **File → Add Package Dependencies** and paste `https://github.com/babkin-dev/design-kit.git`.
For a Swift package, add this dependency to `Package.swift`.

```swift
.package(url: "https://github.com/babkin-dev/design-kit.git", exact: "1.0.0")
```

Add `.product(name: "DesignKit", package: "design-kit")` to your target’s dependencies.

The library is imported as `DesignKit`. The native gallery runs on macOS. Check the platform guards in each component before using it on iOS.

## Quick start

Run `swift run DesignKitPreview` on macOS. Search for a component, open Playground, choose a theme and copy the SwiftUI example. Run `swift test` to exercise layout, editing, accessibility behavior and synthetic paste examples.

Use standard SwiftUI buttons, pickers and toggles with a style, or supply the labels for a choice or disclosure yourself.

```swift
import SwiftUI
import DesignKit

struct Period: View {
    @State private var value = "Week"
    var body: some View {
        ChoiceGroup("Period", selection: $value, options: ["Day", "Week"], name: { $0 }) { option, chosen in
            Text(option).kitSurface(.outline, selected: chosen)
        }
        .kitTheme(.standard)
    }
}
```

[Documentation](docs/README.md) · [Changes](CHANGELOG.md) · [Security](SECURITY.md)

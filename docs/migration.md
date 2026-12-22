# Moving from 0.2.0 to 1.0.0

This is a breaking change. Keep a released app pinned to its current version until its data mapping, settings and update flows have been migrated and tested. Use a local package dependency for trials, then pin version 1.0.0 and commit the resolved package revision.

## Move decisions to the host

| Previous responsibility | New contract |
|---|---|
| Domain-specific dashboards, grouping, limits and thresholds | The host prepares `MetricGroup` and `MetricReading` values or composes its own rows. Keep the original domain tests alongside the host mapping. |
| Dedicated colors for particular services or readings | Define the mapping in the app and pass a tint or set `theme.colors.series`. Use `seriesColor(_:)` for a wrapping palette. |
| A page-specific sidebar breakpoint and inspector layout | Supply `WorkspacePane.collapses(width:below:)` and `InspectorSizing` with host dimensions. A nil width means both panes cannot fit. The host decides how to respond. |
| Stored appearance preference | Bind the footer with `.workspaceAppearance($appearance)` and persist the selection in the host. With no binding the icon is omitted. On macOS call `apply()` when a global appearance change is intended. |
| Installer coordination and recovery paths | The app owns pending decisions, quit handling, verification, rollback and storage. Feed display events to `WorkspaceUpdateProgress` and pass an optional `WorkspaceUpdateSettings.Recovery`. |
| Special handling of a second release stream | Pass an optional `fallback: (key: "extension", title: "Extension")` to `WhatsNewView` or `releases(for:fallback:)`. Without it only the requested key groups versions. |
| Date navigation and period labels | Set `shortcuts: false` on `DayNavigator` to leave keyboard commands to the host. Pass a label closure to `HistoryRangePicker` to localize options. |
| Input normalization | A replacement field passes the exact string. Validate in the save handler. Use `removeWithResult` to return a failure message or nil on success. |

## Source changes

| 0.2.0 | 1.0.0 |
|---|---|
| `AppAppearance.saved` and `AppAppearance.key` | Read the existing raw string from the host preference named `appearance`. Use `.system` if absent or invalid. Apply the saved value at launch, then use `workspaceAppearance(_:)` with a writable binding. |
| `WorkspaceInstall` | Keep the pending decision and shutdown coordination in the host. Pass its action to `WorkspaceUpdateSettings` and describe any previous installation with `Recovery`. |
| Fixed-purpose summary grids and dashboard types | Build `MetricReading` values in your app and use `MetricGrid` with `MetricCard` or your own card content. The [metrics guide](../rules/primitives/metrics.md) shows the data format. |
| `WorkspacePane.collapseWidth` | Use `WorkspacePane.defaultBreakpoint` or pass the host threshold to `collapses(width:below:)`. Nonpositive widths now return false. Check for them separately if the pane should collapse before first layout. |
| Fixed presentation palettes | Use `KitTheme.Colors.seriesColor(_:)` or supply explicit tints. Keep the mapping in your host. |

## Check the interface

Use `SystemsDesign.metricColumnWidth` for the default metric width and `DesignMotion.pan` and `.zoom` for movement. A value-only settings row now uses `SettingsValue`. Prefer inferred view types. Circular checkboxes keep a 16 pt mark with a 28 pt minimum target. Pass a descriptive title for assistive technology. Use `CircleCheckboxStyle(showsLabel: true)` to also display it beside the mark.

Start with the standard theme. Compare small and wide layouts in both appearances, with the sidebar shown and hidden. Exercise nested overrides, empty and unavailable data, keyboard dismissal, label truncation and explicit tint precedence. Verify that settings survive relaunch. Exercise installer failure and cancellation in the host before shipping.

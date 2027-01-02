# Changelog

## [Unreleased]

### Fixed

- A [workspace detail](rules/primitives/app-frame.md#mac-workspace) clips its scrolling content below the Back bar, so a host no longer adds the clipping to each detail page.

## [1.1.1] - 2027-01-02

### Fixed

- A [Mac workspace](rules/primitives/app-frame.md#mac-workspace) without toolbar items keeps the close, minimize and zoom buttons aligned with windows that have a unified toolbar.

## [1.1.0] - 2026-12-23

### Added

- Added `SuggestionField`, a plain Mac text field that offers matches under it with the mention list's look and keys.

### Fixed

- `WorkspaceBackBar` and the controls in a page heading answer clicks in a window with a toolbar. A scroll view below them reached under the toolbar and took the click. On macOS 15 and earlier the system toolbar itself still covers heading controls.

## [1.0.0] - 2026-12-22

### Added

- Added multiple selection, grouped fields, pending action buttons, metric cards, local theme overrides and platform labels in the component index.

### Changed

- Theme tests render directly into a bitmap and check its dimensions, nested color resets and explicit text colors.
- Moved domain interpretation, installer coordination, recovery and preference storage to the host boundary. See the [migration guide](docs/migration.md) before updating.

### Fixed

- Embedded settings block mouse navigation on the underlying page. The mention list inherits its editor’s theme.
- Shared views now follow inherited styles. Charts handle zero and non-finite values, and replacement fields preserve entered text and can report removal failures.

## [0.2.0] - 2026-12-22

### Added

- Shared page titles, pinned detail navigation, flexible summary cards, flat feed lists, settings actions and update progress. Narrow windows can temporarily fold the sidebar without changing the saved layout.
- Settings can open inside the window and resize with it, with a dimmed backdrop and outside-click dismissal.
- Settings tabs adapt to narrow panes. Automation groups now place the manual action beside its status and show reported values on separate rows.

### Changed

- The README and agent guide now point to the [native Mac preview](docs/preview.md) for component search, theme comparisons and SwiftUI examples.

## [0.1.0] - 2026-12-21

### Added

- Interactive theme comparison, component search, shared selection and disclosure behavior, optional surfaces and copyable examples.
- Searchable Swift type index, package installation instructions and contributor guides.

### Fixed

- Swift 6 toolchains with an older macOS SDK can build the same controls without the macOS 26 scroll edge API.
- The paste tests release their private pasteboards on the main actor across Swift 6 toolchains.
- Sample charts use relative range labels. The catalog links to settings and searchable menus.
- Apps can configure their own mention links and preview launch arguments.

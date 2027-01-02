# App frame

The window frame keeps navigation, settings and content aligned across Mac apps.
Use a local theme to customize one window.

- `MainWindowChrome` hides automatic focus outlines on launch and during pointer use. Tab or Shift-Tab restores the system focus indicator. `workspaceSheet` and `workspacePopover` apply the same `KeyboardFocusEffect` inside each presentation, because a presentation does not inherit it. A surface the kit does not present (a stock `.sheet`, a menu-bar panel, a separate window) calls `.workspaceFocusAndScrollRule()`. Keyboard events pass through unchanged.
- `MainWindowChrome` hides horizontal and vertical scrollbars on Mac. Use `workspaceSheet` and `workspacePopover` for presentations. They reapply the window rule inside each presentation. Keep scrolling enabled. Apply the same rule to separate menu windows and native editors. Only `WhatsNewView` shows a vertical scrollbar for its release list, following the Mac’s scrollbar preference. Verify with Show scroll bars set to Always and enough content to overflow.
- The update card underlines its What’s New action in the neutral tint. A window that opts back into the accent (`neutralProminentActions(false)`) uses the system link style. Its filled action is `QuietButtonStyle(.prominent)`, its other actions quiet, on a faint well with a 1 pt outline.

## Mac workspace

The Swift source is `WorkspaceFrame.swift`. Edit the native workspace dimensions in
`tokens/tokens.json`, run the generator and update the package pin in each host. Keep the
window controls in the unified toolbar in windowed mode. Every app uses
`workspaceWindow(sidebarShown:)`. In a titled window with no toolbar, it installs
an empty unified toolbar so macOS places all three window controls at the same
inset as a populated unified toolbar. Setting the style alone leaves the compact
title bar. Let macOS position the controls. Supply a unified toolbar if the app
has its own items. The workspace keeps that toolbar, hides it after full-screen
entry and restores it on exit. Use View → Show/Hide Sidebar (⌃⌘S).

| Window state | Panel origin | Heading origin | Body left | First row origin |
| --- | --- | --- | --- | --- |
| Sidebar shown | 220, 8 | 248, 24 | 244 | 8, 52 |
| Sidebar hidden | 8, 8 | 108, 24 | 32 | — |
| Full screen, shown | 220, 8 | 248, 24 | 244 | 8, 16 |
| Full screen, hidden | 8, 8 | 36, 24 | 32 | — |

All coordinates are points from the top left of the window, for a root page at rest.
Verify the first button’s frame and the heading’s text frame separately.

- `workspaceWindow` supplies the full-screen state and window button clearance.
  `workspacePanel` leaves 8 pt around every exposed edge, with an 8 pt radius.
  When the sidebar is hidden, a pinned heading clears the window buttons by shifting
  72 pt. A scrolling detail without a pinned heading reserves 52 pt inside the panel.
- `WorkspaceHeading` pins the 26 pt bold title and 12 pt secondary text above the
  scroll view. Allow 28 pt on each side, 16 pt above and 8 pt below. Actions wrap
  under a narrow title. `systemsPageLayout()` adds 24 pt on all sides of the body.
  Use 16 pt between cards. Use WorkspacePageHeading for the title and actions, or
  WorkspacePageTitle inside a custom heading. Keep the Back bar above the scroll
  view on detail pages. Use workspaceDetail to preserve list position and enable
  Command–[ and the mouse Back button. It clips the detail below the Back bar. Disable its shortcuts under modal content.
- WorkspaceSidebarState folds the sidebar below 900 pt by default. A manual
  choice at narrow widths lasts until the window widens. Only wide-window choices
  go to the host’s preference store.
- `WorkspaceSidebarFrame` keeps the sidebar 220 pt wide with 8 pt insets.
  `WorkspaceRow` uses a 204 × 30 pt page target, 4 pt between rows, a 20 pt symbol
  column, an 8 pt gap and 13 pt text. Nested compact rows are 26 pt high.
- `WorkspaceAppFooter` keeps the app icon, name and 12 pt version below a divider.
  Clicking the identity opens Settings. Sparkles opens What’s New on demand.
  When the host supplies a preference, the appearance icon cycles System, Light and Dark. `WorkspaceUpdateRow` shows
  the install action above the app identity. The app owns update checks, progress
  and safe installation.

## Overlays

Use workspaceSettings with SettingsPanelShell for settings. Pass the available
size from the modifier into the shell so it stays within the host window during
resize. The backdrop handles outside clicks and blocks the underlying page.
Nested dialogs still use workspaceSheet.

- **Settings** is `SettingsPanelShell`, a sheet over the window and never a window of its own:
  "Settings" and its close button on top, the panes on the left under small group headings (an
  optional lead row above them, such as your account), the chosen pane beside them. The X, Esc or a
  click on the window beside it closes it (`ClosesOnOutsideClick`). It is sized to the window it sits
  on, full size (1000 × 700) when that fits. A pane is a `SettingsPage` of `SettingsGroup`s.
  A row with more than one thing on its right (a value, a spinner, a field, its buttons) holds them in
  `SettingsRowControls`. A problem or a command under a group, which the group's text footer cannot
  hold, takes `.settingsNote()`. Work under way reads as `WorkspaceRows.working("Pairing…")`.
- **What's New** is `WhatsNewView` over the window: the newest release first, each its day and
  version, then its notes under New, Improved, Fixed and To try. The notes are the app's
  `WhatsNew.json` (`WhatsNew`), written at release from the plain-language notes each change adds; an
  app names its own component ("macos").

## Software updates

Place a `WorkspaceUpdateRow` above the app identity and use `WorkspaceUpdateSettings` for preferences. The host checks for releases, verifies downloads, decides when to install, and owns cancellation and rollback. Supply a recovery action only if a previous version is available. Use `workspaceAppearance` with a binding if the footer should expose an appearance switch.

WorkspaceUpdateProgress tracks user-requested checks, download progress,
cancellation and recovery. Keep the ready action compact. Pass notes and a skip
action to WorkspaceUpdateRow only when available. The host remembers skipped
versions and decides when to offer them again.

Use SettingsSecretField for replacement and confirmed removal without reading
back a saved value. SettingsAutomationGroup pairs an automatic setting with a
manual action, status and optional name/value rows. SettingsTabs shows a
segmented choice when the labels fit and a neutral menu when space is tight.
Use the blue accentSwitch style for switches, with neutral
buttons and menus alongside them.

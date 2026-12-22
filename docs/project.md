---
area: personal
purpose: Reusable SwiftUI interface components and a theme playground.
---
# DesignKit

A shared collection of application views grew out of efforts to align window margins, keyboard handling and neutral controls across multiple products. Styling the entire app with one accent affected unrelated menus. Apply a theme locally and let the system supply native interactions. Existing views keep their defaults.

The library separates tokens and generated palettes, native behavior and reusable styles, assembled patterns and a preview executable. Operating systems can offer different controls. Check conditional compilation before using a desktop pattern on iOS.

## Host configuration

Set `DesignKitMentionScheme` in your app’s Info.plist to use an existing URL scheme for mentions. It defaults to `mention`. Use the same value on all platforms that read the same notes.

Workspace captures require both the preview argument and a `WORKSPACE_VISUAL_RUN` directory. Set `DesignKitPreviewArgument` to the host’s fixture launch argument. The default is `-design-kit-preview`.

The [component guide](components.md) covers presentation roles, host data and platform availability. The [migration guide](migration.md) describes the changes since 0.2.0.

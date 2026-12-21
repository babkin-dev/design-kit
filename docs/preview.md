# Preview

On a Mac run `swift run DesignKitPreview`. Choose an appearance or compare light and dark. Use the search field and Return to open the first match. Playground changes the same controls across four sample themes. Select a theme by its heading and copy the example into a SwiftUI project.

For offline screenshots run `swift run DesignKitPreview --capture /tmp/kit-preview` and optionally append `--section playground`. Captures contain synthetic data. Check narrow widths and keyboard navigation in a real window as well.

## Browser playground

[Compare themes and browse the Swift API](https://babkin-dev.github.io/design-kit/). The browser example mirrors selection and disclosure. For the actual SwiftUI rendering and VoiceOver behavior, run the Mac playground.

To preview the site locally, run `python3 -m http.server 8080 --bind 127.0.0.1 --directory docs` from the root. Press / to search, use the arrow keys to choose a result and Return to open its source. Keys 1 through 4 choose the active theme. Press C to copy the Swift example. On narrow screens tap the search field to see the source index.

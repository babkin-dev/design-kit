# Composition and themes

Use SwiftUI controls for native keyboard activation, focus, disabled state and assistive technology. Supply a label to `ChoiceGroup`, `MultiChoiceGroup` or `Reveal` for custom presentation. A collapsed disclosure removes its contents from navigation. Give a single-choice group an initial selection that occurs in its options. Use `kitSurface` for minimal, outlined or filled labels.

## Apply the smallest override

The default is `.standard`. Presets include `.slate`, `.sage`, `.amber`, `.minimal`, `.compact`, `.soft`, `.technical` and `.highContrast`. Presets are values you can copy and edit. A new `.kitTheme` replaces the inherited value. A local `.kitThemeOverride` edits a copy and leaves siblings alone.

```swift
var theme = KitTheme.soft
theme.accent = .teal
theme.metrics.cardPadding = 12
theme.type = .scalable
theme.animationsEnabled = false
theme.showsSectionSymbols = true
```

Section symbols are opt-in. Supply an SF Symbol name to a card section or workspace section and turn on `showsSectionSymbols` to display it beside the title. Apply the value with `.kitTheme(theme)`. Choose the accent before setting an independent `colors.chart` or `colors.selectedFill` because it sets both. An explicit chart tint takes precedence. Status colors and switch tint are separate. A local override can change one role, for example `.kitThemeOverride { $0.colors.chart = .orange }`.

A custom view reads `@Environment(\.kitTheme) private var theme`. Use `theme.colors` for surfaces, outlines, content and chart series, `theme.metrics` for spacing and sizes and `theme.type` for fonts. Static `SystemsDesign` values are the defaults. Native system controls, platform chrome and arbitrary host views retain their own styling unless explicitly styled.

The scalable type preset uses native text styles for content. Test long text and large sizes in the actual layout. Honor Reduce Motion even when local animations are enabled. Pair state colors with text, symbols or weight. Test keyboard operation and VoiceOver in the host window.

# Menus, popovers and choosers (`SearchChooser`, `PlainValueMenu`, `FilterMenu`)

- Anchored to the control that opened it; kept inside the window.
- Arrow keys move, Return chooses, Esc closes; an outside click closes; focus returns to the trigger.
- A long list is a `SearchChooser` with its search field focused; never shrink it with a frame.
- Every icon control has hover help and an accessibility label; a row's ⋯ actions are also its context menu.
- A plain ⋯ menu's label is `WorkspaceRows.moreSymbol()`: secondary, on a square click area, the full target (28) on its own and `DesignTokens.Size.rowAction` (24) beside a row's other controls.
- Menu item symbols draw in the text colour, never the window's tint.
- Keyboard-highlighted choices use `SystemsDesign.selectedFill`. A chosen value has a primary-colour checkmark.

## Suggestions while typing (`SuggestionField`)

- A field whose value comes from a long, searchable set (a place, a book, a colleague) offers matches under it, in the list and with the keys an editor's mentions use.
- The host searches as the text changes and supplies the candidates: a name, a line that tells two alike apart, and a symbol. Debounce a remote search.
- Return, Tab or a click takes the highlighted match and moves to the next field. Esc closes the list first; a second Esc reaches the form.
- Text set from code never opens the list. Say what is wrong in the form's problem line when nothing was chosen.

## Period controls (`PeriodStepper`, `ToolbarSegments`)

- ‹ Today › is one `PeriodStepper`, never three loose buttons: previous, back to now, next on one 30 pt track.
- It sits first, then the scale (`ToolbarSegments`: Day, Week, Month, Year), then any icon menu; 8 pt between them.
- Every track (`PeriodStepper`, `ToolbarSegments`, `toolbarPill`) takes its height, inset, segment padding and
  fills from `ControlMetrics` and `SystemsDesign.trackFill`: the chosen segment is the selected fill, a hovered
  step the hover fill. A pill's words sit where "Today" sits inside the stepper.
- A `SearchChooser` is always `ChooserStyle.width` × `ChooserStyle.height`, its field `ChooserStyle.inset` from the edges.
- The heading already names the period ("November 2026"), so the stepper never repeats it.
- "Today" turns secondary while the current period shows; it never disappears.
- Ranges read in words (Day, Week, Month, Year), never "7d" or "30d".

## Dates and times in a field (`PlainDateValue`, `PlainDateTimeValue`)

- A date or moment reads as words in the text colour, never the stepper date field with its segments and arrows.
- `PlainDateValue` is a day; a click opens a graphical calendar beneath it.
- `PlainDateTimeValue` shows the day and a plain typed time field. It accepts inputs such as `10:36 PM`, `22:36`, `10:36p.m.`, `9a` and `2230`. Return or leaving the field commits the time and formats it for the locale. Invalid text restores the last committed value.
- A form can read the parsed draft while someone types. The field calls the form's submit action on Return after committing a valid time.
- ↑ and ↓ move the time a minute, ⇧ fifteen. `latest` caps the moment (a finished entry never ends after now).

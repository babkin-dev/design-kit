# Sheet (`EditorSheet`)

Create, edit and import on the Mac. Present one `EditorSheet` per flow with [`workspaceSheet`](app-frame.md).

- **Layout:** title, then the form in its own scroll region, then an opaque footer. The form ends where
  the footer starts, so the last field is never under Cancel and Save at any window height. 480 pt wide,
  at most 680 pt tall, at least 260 pt.
- **Footer:** the problem line on the left (invalid value or failed save, word and symbol), Cancel and the
  one filled action on the right.
- The filled action uses the neutral tint and the card background for its label in both appearances. A window opts back into the accent with `.neutralProminentActions(false)` (a call to join, a purchase); nothing else does.
- **Keys:** Esc is Cancel; ⌘Return is the action when it is valid.
- **Saving:** pass `saving`; both buttons and dismissal wait, so a save never runs twice.
- **Failure:** the sheet stays open with every value kept and the reason in the footer.
- **Outside click** closes it as Cancel would, except while saving.
- **Delete** lives in the sheet or the row's menu, behind a confirmation that names what goes.

Checked on Training (Nov 29 2026): add, edit, strength and measurement sheets in a 560 pt window, light
and dark: invalid value, failed save, success, Esc.

## Other sheet content

For a single action, pass `cancellation: nil` and give Escape the same close action. Keep a destructive choice in the form so a keyboard shortcut cannot discard work. Use `usesForm: false` for a custom surface like a photo crop, keeping the title and footer. A standalone input outside the form uses `workspaceField()`.

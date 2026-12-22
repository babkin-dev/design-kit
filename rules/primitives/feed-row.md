# Feed row

Inbox items: wide rows that read the same everywhere.

- What an item is reads from its symbol tile (a calendar for an invitation, the task's type for a task), never a text tag.
- A task symbol tile may take the task’s status colour. The accessible row also names the type and status.
- The title, then one quiet line that starts with the time ("11:20 AM · Sample Person invited you"); the time informs, it does not lead.
- Grouped by day (Today, Yesterday, Earlier this week, Earlier); the group heading is small and secondary.
- A row that opens something takes the whole-row grey hover, never a chevron; one that does not (an invitation) has no hover.
- An invitation shows its answers (Accept, Maybe, Decline), which change at once (optimistic) and put the old one back if refused, then read and clear like any row.
- Actions are separate targets with hover help and context-menu twins. Unread rows carry a small accent dot; read rows grey in place.
- Removing a row offers Undo; nothing destructive happens without it or a confirmation.

## Rows inside a card

Use FlatFeedList and FlatFeedRow to share one surface. The list owns the inset
separators. A row shows the symbol, title, time and optional caption. Set
interactive to false when only the trailing controls act on a row. Dimming the
text leaves those controls at full contrast.

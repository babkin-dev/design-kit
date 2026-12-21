# Record table (`RecordList`, `RecordRow`)

Records with a date: sessions, measurements, posts.

- One table, newest first, under small uppercase column headings (`EyebrowText`, as in Tasks) (`columns`,
  `dated: true`): Date, the record, then right-aligned figures in fixed widths.
- A group heading (a year) sits `SystemsDesign.groupHeadingTop` below the rows before it and
  `groupHeadingBottom` above its own, the spacing of Tasks' groups and a feed's days.
- One line per record. An inapplicable cell is empty, never a dash in every row.
- No group totals and no per-week or per-month headings: counts and totals are the page's figures. Split
  under a year heading only when the rows span years (`RecordGroup.byYear`).
- A row that opens something has a whole-row grey hover; dated rows carry no chevron.
- It is a stack in the page's scroll: never a `List` with a guessed height inside a page.

## Native list selection

Apply `neutralListRow(selected:)` to each selectable Mac list row and use the list’s
selection binding to determine which row is selected. The kit draws a neutral
fill and the native list continues to handle keyboard navigation.

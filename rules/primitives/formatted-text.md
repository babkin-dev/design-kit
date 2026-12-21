# Formatted text

`MarkdownEditor` (with `MarkdownField` in forms) is the one editor for notes, ideas and task
descriptions. The text is stored as Markdown and drawn formatted as you type. Its syntax is never shown,
except a link's address while the caret is inside it.

| Style | Stored as | Key |
|---|---|---|
| Bold, Italic, Strikethrough | `**x**`, `*x*`, `~~x~~` | ⌘B, ⌘I, ⇧⌘X |
| Monostyled | `` `x` `` | ⇧⌘M |
| Link | `[x](url)` | ⌘K |
| Title, Heading, Subheading | `# `, `## `, `### ` at the start of a line | ⇧⌘T, ⇧⌘H, ⇧⌘J |
| Body | the line's style removed | ⇧⌘B |
| Bulleted, Numbered List | `- `, `1. ` | ⇧⌘8, ⇧⌘7 |
| Checklist | `- [ ] `, `- [x] ` | ⇧⌘L |
| Block Quote | `> ` | ⌘' |

- **One Format menu** (`MarkdownFormatMenu`, the `textformat` symbol, as Apple Notes' Aa): the
  word styles as a row of symbols at the top, then the line styles, the lists, and Block Quote.
  A form field shows it small in its corner, in the text colour.
- **Checklist:** a circle replaces the marker. Clicking the circle ticks the item, a ticked item
  turns grey, and Return starts an unticked one. A page may put `MarkdownChecklistButton` beside
  the menu, as Apple Notes does.
- **Lists:** Return starts the next item, and on an empty item steps out one level, then ends the
  list. Tab makes the item a sublist of the one above (four spaces, one level at a time, as deep as
  wanted) and ⇧Tab takes it back, for bulleted, numbered and checklist items alike. Numbers follow
  their place: removing, adding or moving an item renumbers its list from 1, and a sublist counts by
  itself. Only the lists an edit touches are renumbered; words between two lists part them, an empty
  line does not.
- **Backspace just after a line's marker** removes the whole marker (a sublist item steps out
  first), never half of it.
- **Formatting never leaks.** A hidden mark has one caret stop: outside emphasised words, and after a
  line's marker. So the end of a bold word is after the bold, and every arrow press moves. Words
  typed straight after ⌘B stay in the style until ⌘B again or the caret moves away. ⌘B on a
  selection marks the words on each line only, leaving spaces, line breaks and line markers outside,
  and a run left with a space inside its mark or with nothing in it is tidied when the caret leaves.
- **A line style replaces the one before it.** Applying the style a line already has makes it body
  text again. Body leaves a list's own marker in place.
- **Mentions:** one list for every editor (`mentions:` on `MarkdownEditor` and `MarkdownField`); the
  app decides what "@" offers. The list opens under the "@" and stays there while the words after it
  narrow it. It never takes the keyboard: typing, ↑/↓ (wrapping at both ends), Return or Tab to
  choose and Esc to close all go through the text. The highlighted choice stays highlighted while
  it is still offered; a moving pointer takes the highlight, a resting one does not. Esc keeps
  the list closed until another "@" is typed. The typed letters are semibold in each name. A
  mention is stored as `[@Name](mention://kind/id)` and drawn as its name.
- **Pictures:** an editor given `pictures:` (`MarkdownPictures`) takes a pasted or dropped image,
  hands its bytes to the app to keep, and writes `![name](address)` on a line of its own. The
  picture is drawn in the text at up to the text's width; its syntax never shows, the caret steps
  over it and Backspace after it removes all of it. A small spinner shows while the app keeps
  it. Without `pictures:` an editor treats a picture as text, as before.
- **Paste keeps the structure, not the look.** ⌘V reads the richest thing copied: a web page's or
  mail's HTML, else RTF (Notes, Pages, TextEdit, Xcode, and Word, whose RTF is cleaner than its
  HTML), else plain text (`MarkdownPaste`, `MarkdownPasteboard`). Headings, bold, italic,
  strikethrough, links, nested bulleted, numbered and checklist items, quotes and monostyled words
  come through as the editor's own syntax. A code block becomes one monostyled line per line; a table
  one line per row with tab-separated cells and a bold header, and two or more tabbed lines in a row
  share tab stops set by their widest cells, so the columns line up (`alignColumns`); a web picture `![alt](address)` in an
  editor with `pictures:`. Fonts, colours, sizes, highlights, tracking pixels, footnote numbers and
  buttons are dropped; text that is bigger than the body and short becomes a heading. Nothing the
  editor cannot draw is left behind: no tags, entities or invisible characters. Plain text, and
  Markdown copied from a code editor, is pasted exactly as written. Paste and Match Style (⌥⇧⌘V)
  pastes the plain words.
- **Where a paste lands:** one line joins the line it lands in; several lines start on a line of their
  own, and the words after the caret keep their line's style. Items pasted into a list nest under the
  item the caret is in. Inside a link or a formatted run the paste is plain. Each paste is one undo
  step. `PasteTests` compares synthetic pasteboards in `Fixtures/Paste` with their expected Markdown.
- **⌘Return** runs `submit:` where an editor sends what was typed (a comment).
- **Typing cost does not grow with the text.** An edit restyles only the lines it touched, because
  every mark is confined to its line; only what is on screen is marked for drawing. A change at or
  above a title line restyles everything. `EditorTests` checks the line-only result against a
  whole restyle and prints both timings.
- **Not offered:** underline, which Markdown has no syntax for, and tables beyond tab-separated rows.

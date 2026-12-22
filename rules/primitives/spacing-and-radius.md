# Spacing and corners

These measurements describe the standard theme. A local theme can change the spacing and radii together.

## Spacing: one scale

- Every gap and padding is on one scale: **4, 8, 16, 24, 32, 48**. Never 13, 15 or 22. The roles are `DesignTokens.Space`: `tight` 4, `row` 8, `item` and `card` 16, `page` 24, `section` 32, `block` 48. `hairline` (2) is for borders and optical nudges, never a gap.
- Most screens need three values: **tight 8, default 16, section 32**.
- Space inside a group is smaller than space between groups: 8 between a label and its field, 32 between sections. The eye then sees the groups without a divider.
- Padding follows the type: a control's text gets 8–12 of padding (`QuietButtonStyle` keeps its own); a large title gets 32 of air below it.
- Edges land on the 8 grid where they can.
- `scripts/lint.py` refuses a `spacing:` or `.padding(…)` literal off the scale (rules `spacing-off-scale`, `padding-off-scale`). An optical inset below 4 (a track's 2 pt) is allowed; anything else needs a `design-lint: allow <reason>` comment.

## Corners: share the centre

A rounded shape inside another (a button in a card, a page panel in the window, a pill in a track) uses `SystemsDesign.nestedRadius(outer:gap:border:own:)`:

1. **Share the centre.** Close together, inner = outer − gap: 12 − 4 = 8, so the gap is even all the way round.
2. **Count the border.** A border sits between the edges too: 12 − 1 − 4 = 7.
3. **The exception.** With more room the subtraction runs out (12 − 1 − 11 = 0, a square corner that no longer pairs). The inner corner never goes below half the outer radius (6 for 12), and as the edges move apart it eases back to its own radius, fully at a gap of twice the outer radius (24 for 12).

Capsules inside capsules are always concentric. `SystemsDesign.panelRadius` is the page panel's corner, concentric with the macOS 26 window (`windowRadius` 16, `panelInset` 8: 8). A row that stands alone in a list uses `rowRadius` (8); cards `cardRadius` (12); controls `controlRadius` (6).

Three more corners belong to the iPhone alone and are used nowhere else: `DesignTokens.Radius.wideBar` (3, a reading's chart bars, beside `bar` 2 on the other charts), `mark` (14, the app's mark as a picture) and `viewfinder` (16, the pairing camera's frame).

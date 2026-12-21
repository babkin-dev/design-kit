# Charts (`DotBars`, `BarList`)

- Amounts from zero over time are `DotBars`, the signature chart: one column per bucket, filled from the
  bottom in the accent, empty dots in `emptyFill`.
- Rankings are `BarList`: tinted bars behind the labels, value in its own column.
- Levels over time are a 2 pt line over a soft area; points only on the chosen and latest day.
- One series is the accent; several use the six series colours in order. Status tones never appear.
- A level's last minutes beside its figure is a `Sparkline`: a thin line over a soft wash on a fixed scale
  (0–100 for a share), so cards side by side compare. A missing reading breaks the line; it is never drawn
  as zero or bridged. Each metric on a card keeps its own series colour.
- A family of readings keeps one colour wherever it is drawn (`SystemsDesign.BodyColour`: sleep the accent,
  recovery sage, the heart's readings a muted rose). The colour names the family, never the day's state: a
  recovery zone is a `StatusLabel` on its figure, so a red day never recolours the history.

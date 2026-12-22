# Charts (`DotBars`, `BarList`)

- Amounts from zero over time are `DotBars`, the signature chart: one column per bucket, filled from the
  bottom in the accent, empty dots in `emptyFill`.
- Rankings are `BarList`: tinted bars behind the labels, value in its own column.
- Levels over time are a 2 pt line over a soft area; points only on the chosen and latest day.
- One series is the accent; several use the six series colours in order. Status tones never appear.
- A level's last minutes beside its figure is a `Sparkline`: a thin line over a soft wash on a fixed scale
  (0–100 for a share), so cards side by side compare. A missing reading breaks the line; it is never drawn
  as zero or bridged. Each metric on a card keeps its own series colour.
- Assign stable series colors in the host. Use a label or symbol to describe the status separately.
- Supply a label for each column of a dot chart. Values scale to the largest positive number. Negative and non-finite amounts draw as zero. Use a sparkline when missing samples have meaning.
- Bar rows keep their input order. Sort them in the host when displaying a ranking.

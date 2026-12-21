# Figures and cards (`FactStrip`, `CardSection`)

- A page of several blocks leads with one `FactStrip`: two to five figures, a small grey label over a large
  light value with its unit small beside it, and at most one short note. A figure's state (a recovery
  zone) is a `StatusLabel` before that note (`Fact.status`); the value stays in the text colour.
- Every other block is one `CardSection`: title, an optional quiet verdict, its controls on the right.
  Cards side by side share a height (`SystemsCardGrid`). Cards never nest.
- A collection page (Tasks, Notes, Meetings) is one open list, not cards.
- Figures inside a card's meters or reading rows (an AI limit, a device reading) use `meterFont`: smaller
  and calmer than a lead figure.
- Parts of one whole (sleep stages, time by activity) are a `ProportionBar` over one `ShareRow` per part:
  an 8 pt swatch, the name, its amount and its share in a fixed column. One family colour fades by
  opacity from the largest or deepest part; a remainder (awake, other) is `emptyFill`.
- A reading judged against the person's own normal is a `BaselineRow`: symbol in the family colour,
  name, value, then "usual N" in a fixed 84 pt column so values align down the card. Missing is "—".
- A figure that needs a look carries a `WarningMark` beside it: a small triangle in the warning tone, its
  words in the tooltip and for VoiceOver. It sits in the figure's line, so a card with one is the same
  height as a card without; never a sentence that grows the card.

# AI agent usage (`AgentUsageCards`, `AgentUsageDetail`)

Map usage data to plain values (`AgentAccount`, `AgentLimit`,
`AgentUsageHistory`) and supply the agent artwork.
The library formats the values and draws the cards.

- **Cards.** Use the same flexible columns as [device cards](device-views.md).
  Each account shows the agent's mark tile, the
  account's name ("Claude Code · work"; an account the service found by itself is the agent's name alone), the
  Macs that report it and when it was last checked, and a chevron. Below, one meter per limit it has,
  Session then Week: the percent used over a thin bar in the agent's colour, and when it resets in few
  words. A small `WarningMark` sits beside the figure only when the limit runs out before it resets; its
  words are the tooltip. A card without a current limit says "No current limits" in the meters' place,
  so every card is one height. No token totals on a card.
- **Agent page.** The heading is the page's own: the mark, the name, the reporting Macs, and the period
  (Today, 7 days, 30 days, All) beside it, or under it when the window is narrow.
  Then Cost, Tokens, Requests and Cache savings for the period; each account's limits (Session, Week and
  Claude's Sonnet allowance, with exact reset times and the account's all-device tokens); cost and
  tokens side by side, by the hour for Today (24 columns, every sixth hour named) and by the day, week
  or month for longer periods (a Mac that reports no hours keeps Today as one day's column); the models, each with its share, tokens and cost in one row; the token mix
  and each Mac's share.
- **Missing is not zero.** A figure no Mac reported is "—", never "0"; days with no record are empty
  dots, never a zero bar. History and pricing gaps are not announced: the figures show what is known.
- **Colour.** Each agent has one colour token (`color.agent`: Claude, Codex, Gemini) for its meters,
  charts and model shares. Warnings use the status tone, never the agent colour.

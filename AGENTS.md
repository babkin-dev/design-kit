# DesignKit

Start with [the library map](docs/README.md). Run `swift test` and `python3 scripts/build.py --check`.
Use [the interaction rules](rules/primitives/styles.md). Keep the catalog self-contained, with synthetic data only.
Edit values in tokens/tokens.json. Run `python3 scripts/build.py` to regenerate Swift and web palettes.
Run `python3 scripts/catalog.py --check` to verify the source index. Regenerate it with `python3 scripts/catalog.py`.

## What belongs in the package

- **Library** — layout, tokens, styles, accessibility and interaction behavior that work with arbitrary content. A chart draws the points and tint it receives. A control manages focus and invokes a supplied action.
- **Host** — screen composition, route destinations, domain models, product copy, brand palettes, preference storage and decisions about the data. The caller decides which value merits a warning and what happens on selection.
- **Decision test** — could an unrelated app use this API unchanged and test it with invented data? Check defaults, enum cases, icons and sample text as closely as type names. Keep a workflow in the host if its fields and callbacks recreate a specific screen, even with every label replaced. Keep the adapter and its tests in the host if the rule cannot be separated.
- Dependencies point from host to library. Never import or identify a consuming app, read its settings or link to its private sources.

## Public contributions

- Every push is public, including the first push of a branch. Write tests and examples from scratch with invented data. Never copy a host’s files, fixtures, history or agent instructions.
- Exclude real records, identifying details, activity traces, machine paths, credentials, keys and private links. Review the outgoing commits, filenames, branch and tag names, issue and PR text, CI output and release attachments. Inspect rendered examples and strip image metadata before sharing.
- If unsure, hold the change and ask the maintainer privately without quoting sensitive values. On suspected exposure, stop publication and arrange credential rotation where needed. Deleting a file leaves its history visible.

Use a public Git identity with a no-reply email. Send changes through a pull request for maintainer review. Keep this guide canonical. CLAUDE.md links to it.

# DesignKit

Start with [the library map](docs/README.md). Run `swift test` and `python3 scripts/build.py --check`.
Use [the interaction rules](rules/primitives/styles.md). Keep the catalog self-contained, with synthetic data only.
Edit values in tokens/tokens.json. Run `python3 scripts/build.py` to regenerate Swift and web palettes.
Run `python3 scripts/catalog.py --check` to verify the source index. Regenerate it with `python3 scripts/catalog.py`.

## Public contributions

Share reusable controls, accessibility behavior, layout, design tokens and styles. Supply content, navigation, actions and preferences from the host. Keep product branding and workflows outside the package.

Use original synthetic data in examples and tests. Never include real records, identifying details, usage history, machine paths, credentials or private links. Inspect screenshots and their metadata. Review every commit, filename, message, log and attachment before sharing. If the content is uncertain, keep it private and consult the maintainer.

Use a public Git identity with a no-reply email. Send changes through a pull request for maintainer review. Keep this guide canonical. CLAUDE.md links to it.

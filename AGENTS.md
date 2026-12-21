# DesignKit

Start with [the library map](docs/README.md). Run `swift test` and `python3 scripts/build.py --check`.
Use [the interaction rules](rules/primitives/styles.md). Keep the catalog self-contained, with synthetic data only.
Edit values in tokens/tokens.json. Run `python3 scripts/build.py` to regenerate Swift and web palettes.
Run `python3 scripts/catalog.py --check` to verify the source index. Regenerate it with `python3 scripts/catalog.py`.

#!/usr/bin/env python3
"""Turn tokens/tokens.json into the Swift, CSS and Python files every product reads.

    python3 scripts/build.py          # write the generated files
    python3 scripts/build.py --check  # fail when a generated file differs from tokens.json

Generated files carry a header and are never edited by hand.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKENS = ROOT / "tokens/tokens.json"
NATIVE = ROOT / "native/Sources/DesignKit"
WEB = ROOT / "web"
HEADER = "Generated from tokens/tokens.json by scripts/build.py in the design repository. Do not edit."


def load() -> dict:
    tokens = json.loads(TOKENS.read_text())
    # A colour role ("{color.series.sage}") takes its target's light and dark values.
    for _, token in leaves(tokens["color"]):
        if isinstance(token["$value"], str) and token["$value"].startswith("{"):
            target = resolve(tokens, token["$value"])
            token["$value"] = target["$value"]
            token["$extensions"] = target.get("$extensions", {})
    return tokens


def leaves(node: dict, path: tuple[str, ...] = ()):
    """Every token (a dict with $value) under node, with its dotted path."""
    for key, value in node.items():
        if key.startswith("$") or not isinstance(value, dict):
            continue
        if "$value" in value:
            yield path + (key,), value
        else:
            yield from leaves(value, path + (key,))


def resolve(tokens: dict, reference: str) -> dict:
    node = tokens
    for part in reference.strip("{}").split("."):
        node = node[part]
    return node


def colour(token: dict) -> tuple[str, str]:
    """(light, dark) as 8-digit #RRGGBBAA, upper case."""
    def full(value: str) -> str:
        value = value.lstrip("#").upper()
        return value if len(value) == 8 else value + "FF"
    light = token["$value"]
    dark = token.get("$extensions", {}).get("org.designkit.dark", light)
    return full(light), full(dark)


def number(token: dict) -> float:
    value = token["$value"]
    return value["value"] if isinstance(value, dict) else value


def camel(parts: tuple[str, ...]) -> str:
    head, *rest = parts
    return head + "".join(part[:1].upper() + part[1:] for part in rest)


def kebab(parts: tuple[str, ...]) -> str:
    out = []
    for part in parts:
        word = "".join("-" + c.lower() if c.isupper() else c for c in part)
        out.append(word)
    return "-".join(out)


def fmt(value: float) -> str:
    return str(int(value)) if float(value).is_integer() else str(value)


# ---------------------------------------------------------------- Swift

def swift(tokens: dict) -> dict[Path, str]:
    colours = list(leaves(tokens["color"]))
    lines = [f"// {HEADER}", "import CoreGraphics", "",
             "/// Every value of the look, the same in every app. Colours are 0xRRGGBBAA (light, dark).",
             "public enum DesignTokens {", "    public enum Colour {"]
    for path, token in colours:
        light, dark = colour(token)
        lines.append(f"        public static let {camel(path)}: (light: UInt32, dark: UInt32) = (0x{light}, 0x{dark})")
    lines.append("        /// The six chart series in order.")
    series = ", ".join(camel(("series", name)) for name, _ in tokens["color"]["series"].items() if not name.startswith("$"))
    lines.append(f"        public static let series: [(light: UInt32, dark: UInt32)] = [{series}]")
    lines.append("    }")

    def group(name: str, node: dict, kind: str = "CGFloat", per: int = 1):
        lines.append(f"    public enum {name} {{")
        for path, token in leaves(node):
            # Divided, not multiplied by a fraction: 350 × 0.001 is not the double nearest 0.35.
            value = number(token) / per
            lines.append(f"        public static let {camel(path)}: {kind} = {fmt(value) if kind != 'Double' else repr(float(value))}")
        lines.append("    }")

    group("Space", tokens["space"])
    group("Radius", tokens["radius"])
    group("Size", tokens["size"])
    group("Workspace", tokens["workspace"])
    group("FontSize", tokens["font"]["size"])
    lines.append("    /// Durations in seconds. Reduce Motion removes every animation.")
    group("Duration", tokens["motion"]["duration"], "Double", 1000)
    lines.append("}")
    lines.append("")
    tokens_swift = "\n".join(lines)

    # The palette older code reads, from the same tokens.
    def pair(token: dict) -> str:
        light, dark = colour(token)
        return f"(0x{light[:6]}, 0x{dark[:6]})"
    c = tokens["color"]
    palette = [f"// {HEADER}", "public enum NativePalette {"]
    for name, token in [("chrome", c["surface"]["chrome"]), ("page", c["surface"]["page"]), ("card", c["surface"]["card"]),
                        ("raised", c["surface"]["raised"]), ("accent", resolve(tokens, tokens["themes"]["apps"]["accent"])),
                        ("neutral", c["accent"]["neutral"]),
                        ("ok", c["status"]["ok"]), ("warning", c["status"]["warning"]), ("failed", c["status"]["failed"]),
                        ("bodySleep", c["body"]["sleep"]), ("bodyRecovery", c["body"]["recovery"]), ("bodyHeart", c["body"]["heart"])]:
        palette.append(f"    public static let {name}: (light: UInt32, dark: UInt32) = {pair(token)}")
    palette.append("    public static let control: (light: UInt32, dark: UInt32) = accent")
    palette.append("    public static let series: [(light: UInt32, dark: UInt32)] = [")
    for name, token in c["series"].items():
        if not name.startswith("$"):
            palette.append(f"        {pair(token)},")
    palette.append("    ]")
    palette.append(f"    public static let cardRadius = {fmt(number(tokens['radius']['card']))}")
    palette.append("}")
    palette.append("")
    return {NATIVE / "DesignTokens.swift": tokens_swift, NATIVE / "NativePalette.swift": "\n".join(palette)}


# ---------------------------------------------------------------- CSS

def css_colour(hex8: str) -> str:
    return "#" + (hex8[:6] if hex8.endswith("FF") else hex8).lower()


def css(tokens: dict, theme: str) -> str:
    chosen = {key: resolve(tokens, ref) for key, ref in tokens["themes"][theme].items() if not key.startswith("$")}
    light: list[str] = []
    dark: list[str] = []
    for path, token in leaves(tokens["color"]):
        if path[0] in ("accent", "onAccent"):
            continue
        lo, hi = colour(token)
        name = "--ds-" + kebab(path)
        light.append(f"  {name}: {css_colour(lo)};")
        dark.append(f"  {name}: {css_colour(hi)};")
    for key, token in chosen.items():
        lo, hi = colour(token)
        light.append(f"  --ds-{kebab((key,))}: {css_colour(lo)};")
        dark.append(f"  --ds-{kebab((key,))}: {css_colour(hi)};")

    static = []
    for group, unit in (("space", "px"), ("radius", "px"), ("size", "px")):
        for path, token in leaves(tokens[group]):
            static.append(f"  --ds-{group}-{kebab(path)}: {fmt(number(token))}{unit};")
    for path, token in leaves(tokens["font"]["size"]):
        static.append(f"  --ds-font-size-{kebab(path)}: {fmt(number(token))}px;")
    for path, token in leaves(tokens["font"]["reading"]):
        static.append(f"  --ds-font-reading-{kebab(path)}: {fmt(number(token))}rem;")
    for path, token in leaves(tokens["font"]["family"]):
        families = ", ".join(f'"{f}"' if " " in f else f for f in token["$value"])
        static.append(f"  --ds-font-{kebab(path)}: {families};")
    for path, token in leaves(tokens["font"]["weight"]):
        static.append(f"  --ds-font-weight-{kebab(path)}: {token['$value']};")
    for path, token in leaves(tokens["motion"]["duration"]):
        static.append(f"  --ds-duration-{kebab(path)}: {fmt(number(token))}ms;")
    for path, token in leaves(tokens["motion"]["easing"]):
        static.append(f"  --ds-ease-{kebab(path)}: cubic-bezier({', '.join(fmt(v) for v in token['$value'])});")

    # shadcn/ui names, so its components take the look with no other change.
    aliases = """  --background: var(--ds-surface-page);
  --foreground: var(--ds-text-primary);
  --card: var(--ds-surface-card);
  --card-foreground: var(--ds-text-primary);
  --popover: var(--ds-surface-raised);
  --popover-foreground: var(--ds-text-primary);
  --primary: var(--ds-accent);
  --primary-foreground: var(--ds-on-accent);
  --secondary: var(--ds-fill-hover);
  --secondary-foreground: var(--ds-text-primary);
  --muted: var(--ds-fill-hover);
  --muted-foreground: var(--ds-text-secondary);
  --accent: var(--ds-fill-hover);
  --accent-foreground: var(--ds-text-primary);
  --destructive: var(--ds-status-failed);
  --border: var(--ds-line-strong);
  --input: var(--ds-line-field);
  --ring: var(--ds-accent);
  --radius: 8px;
  --chart-1: var(--ds-accent);
  --chart-2: var(--ds-series-sage);
  --chart-3: var(--ds-series-sand);
  --chart-4: var(--ds-series-plum);
  --chart-5: var(--ds-series-clay);
  /* Compatibility aliases for existing layouts. */
  --workspace-chrome: var(--ds-surface-chrome);
  --workspace-page: var(--ds-surface-page);
  --workspace-card: var(--ds-surface-card);
  --workspace-raised: var(--ds-surface-raised);
  --workspace-accent: var(--ds-accent);
  --workspace-ok: var(--ds-status-ok);
  --workspace-warning: var(--ds-status-warning);
  --workspace-failed: var(--ds-status-failed);
  --workspace-card-radius: var(--ds-radius-card);"""
    out = [f"/* {HEADER} Theme: {theme}. */",
           "/* Light by default; dark with the system setting, or with a .dark class (next-themes). */",
           ":root {", "  color-scheme: light dark;", *light, *static, aliases, "}",
           "@media (prefers-color-scheme: dark) {", "  :root:not(.light) {", *("  " + l for l in dark), "  }", "}",
           ".dark {", "  color-scheme: dark;", *dark, "}", ".light {", "  color-scheme: light;", "}", ""]
    return "\n".join(out)


def tailwind() -> str:
    """Tailwind v4 names for the tokens: bg-surface-card, text-secondary, rounded-card, duration-quick…"""
    return f"""/* {HEADER} */
/* Import after the theme CSS: Tailwind v4 classes for the design tokens, plus shadcn's names. */
@theme inline {{
  --color-background: var(--background);
  --color-foreground: var(--foreground);
  --color-card: var(--card);
  --color-card-foreground: var(--card-foreground);
  --color-popover: var(--popover);
  --color-popover-foreground: var(--popover-foreground);
  --color-primary: var(--primary);
  --color-primary-foreground: var(--primary-foreground);
  --color-secondary: var(--secondary);
  --color-secondary-foreground: var(--secondary-foreground);
  --color-muted: var(--muted);
  --color-muted-foreground: var(--muted-foreground);
  --color-accent: var(--accent);
  --color-accent-foreground: var(--accent-foreground);
  --color-destructive: var(--destructive);
  --color-border: var(--border);
  --color-input: var(--input);
  --color-ring: var(--ring);
  --color-chart-1: var(--chart-1);
  --color-chart-2: var(--chart-2);
  --color-chart-3: var(--chart-3);
  --color-chart-4: var(--chart-4);
  --color-chart-5: var(--chart-5);
  --color-chrome: var(--ds-surface-chrome);
  --color-page: var(--ds-surface-page);
  --color-surface: var(--ds-surface-card);
  --color-raised: var(--ds-surface-raised);
  --color-text: var(--ds-text-primary);
  --color-secondary-text: var(--ds-text-secondary);
  --color-tertiary-text: var(--ds-text-tertiary);
  --color-hairline: var(--ds-line-hairline);
  --color-hover: var(--ds-fill-hover);
  --color-selected: var(--ds-fill-selected);
  --color-ok: var(--ds-status-ok);
  --color-warning: var(--ds-status-warning);
  --color-failed: var(--ds-status-failed);
  --color-brand: var(--ds-accent);
  --color-on-brand: var(--ds-on-accent);
  --radius-sm: var(--ds-radius-small);
  --radius-md: var(--ds-radius-control);
  --radius-lg: var(--ds-radius-control);
  --radius-xl: var(--ds-radius-card);
  --radius-card: var(--ds-radius-card);
  --radius-control: var(--ds-radius-control);
  --font-sans: var(--ds-font-sans);
  --font-mono: var(--ds-font-mono);
  --ease-standard: var(--ds-ease-standard);
}}
"""


def python_module(apps_css: str) -> str:
    return f'"""{HEADER}"""\n\nWORKSPACE_CSS = """{apps_css}"""\n'


def outputs() -> dict[Path, str]:
    tokens = load()
    files = swift(tokens)
    apps = css(tokens, "apps")
    files[WEB / "tokens.css"] = apps
    files[WEB / "tokens-reading.css"] = css(tokens, "reading")
    files[WEB / "tailwind-theme.css"] = tailwind()
    files[WEB / "appearance.py"] = python_module(apps)
    return files


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    stale = []
    for path, text in outputs().items():
        if path.is_file() and path.read_text() == text:
            continue
        if args.check:
            stale.append(path.relative_to(ROOT))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
            print(f"wrote {path.relative_to(ROOT)}")
    for path in stale:
        print(f"out of date: {path} (run python3 scripts/build.py)")
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())

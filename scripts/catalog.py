"""Generate the searchable source index for people and software clients."""
import argparse
import json
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
package = json.loads(subprocess.check_output(["swift", "package", "dump-package"], cwd=root))
repo = "design-kit"
origin = "https://github.com/babkin-dev/" + repo
symbols = []
for target in package["targets"]:
    if target["type"] != "regular":
        continue
    folder = root / (target.get("path") or "Sources/" + target["name"])
    for source in sorted(folder.rglob("*.swift")):
        scope = ""
        public_extension = False
        guards = []
        for line in source.read_text().splitlines():
            directive = line.strip()
            if directive.startswith("#if "):
                guards.append(directive[4:])
                continue
            if directive == "#else":
                guards[-1] = "!(" + guards[-1] + ")"
                continue
            if directive == "#endif":
                guards.pop()
                continue
            if directive.startswith("#elseif"):
                raise SystemExit(f"unhandled conditional in {source.name}")
            top = re.match(r"^(?:@\w+ )*(public )?(?:final )?(struct|class|actor|enum|protocol|typealias|extension) ([\w.]+)", line)
            if top:
                scope = top[3]
                public_extension = bool(top[1] and top[2] == "extension")
            if line.startswith("}"):
                scope, public_extension = "", False
            match = re.match(r"^( {4})?(?:@\w+ )*(public )?(?:(?:static|final|nonisolated|mutating) )*(struct|class|actor|enum|protocol|typealias|func) (\w+)", line)
            if not match or not (match[2] or (public_extension and match[1])):
                continue
            kind, name = match[3], match[4]
            if match[1] and scope:
                name = scope + "." + name
            entry = dict(module=target["name"], kind=kind, name=name, source=str(source.relative_to(root)))
            platforms = ["macOS", "iOS"]
            for condition in guards:
                if "os(macOS)" in condition:
                    platforms = [p for p in platforms if (p == "macOS") != condition.startswith("!")]
            if not platforms:
                continue
            entry["platforms"] = platforms
            if any("DEBUG" in condition for condition in guards):
                entry["debugOnly"] = True
            if entry not in symbols:
                symbols.append(entry)
if not symbols:
    raise SystemExit("no indexed declarations found")
symbols.sort(key=lambda entry: (entry["module"], entry["name"]))
metadata = dict(package=package["name"], repository=origin + ".git", license="MIT",
                platforms=package["platforms"], products=[product["name"] for product in package["products"]],
                symbols=symbols)
markdown = ["# Swift API index", "", "Browse the [component guide](components.md) for examples. "
            "This index lists types and functions. Follow a source link for properties, overloads and exact availability.",
            "", "| Module | Type or function | Declaration | Platform |", "|---|---|---|---|"]
for row in symbols:
    support = ", ".join(row["platforms"]) + (" (debug)" if row.get("debugOnly") else "")
    markdown.append("| {module} | [{name}](../{source}) | {kind} | ".format(**row) + support + " |")
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--check", action="store_true")
args = parser.parse_args()
for path, text in (("docs/catalog.json", json.dumps(metadata, indent=2) + "\n"),
                   ("docs/catalog.md", "\n".join(markdown) + "\n")):
    if args.check:
        if (root / path).read_text() != text:
            raise SystemExit(f"{path} needs python3 scripts/catalog.py")
    else:
        (root / path).write_text(text)
print(len(symbols), "indexed declarations")

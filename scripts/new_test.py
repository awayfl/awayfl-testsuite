#!/usr/bin/env python3
"""Create a new AwayFL AS3 test from the shared GridTestBase framework and compile with mxmlc."""

import argparse
import json
import re
import stat
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEST_SOURCES = ROOT / "test_sources"
TESTS_DIR = ROOT / "tests"
SRC_TESTS = ROOT / "src" / "tests"

NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
TAG_RE = re.compile(r"^[a-z0-9][a-z0-9_-]*$")


DEFAULT_WIDTH = 550
DEFAULT_HEIGHT = 400


def render_as3(name: str, width: int = DEFAULT_WIDTH, height: int = DEFAULT_HEIGHT) -> str:
    return (
        "package {\n"
        "\timport flash.display.Sprite;\n"
                "\n"
        f'\t[SWF(width="{width}", height="{height}", frameRate="24", backgroundColor="#102A4C")]\n'
        f"\tpublic class {name} extends GridTestBase {{\n"
        "\t\toverride protected function setup():void {\n"
        f"\t\t\tinitGrid(2, 2, {width}, {height});\n"
        "\n"
        '\t\t\tvar p0:Sprite = addPanel(0, 0, "1  reference grid");\n'
        "\t\t\tvar g0:Sprite = makeGrid(200, 140, 0xE04848, 0xF2C230, 20);\n"
        "\t\t\tmark(g0, 40, 20, 0x28C850, 20);\n"
        "\t\t\tp0.addChild(g0);\n"
        "\t\t\toutline(p0, 0, 0, 200, 140);\n"
        '\t\t\tcheckEqual("grid width", g0.width, 200);\n'
        "\n"
        '\t\t\tvar p1:Sprite = addPanel(1, 0, "2  case B");\n'
        "\t\t\tvar g1:Sprite = makeGrid(200, 140, 0x2850DC, 0xF0C828, 20);\n"
        "\t\t\tp1.addChild(g1);\n"
        "\t\t\toutline(p1, 0, 0, 200, 140);\n"
        '\t\t\tcheck("panel 2 added", p1.numChildren >= 2);\n'
        "\t\t}\n"
        "\t}\n"
        "}\n"
    )


def render_build_sh(name: str, width: int = DEFAULT_WIDTH, height: int = DEFAULT_HEIGHT) -> str:
    return f"""#!/bin/bash
# Build {name}.swf with Apache Flex mxmlc
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

# Resolve mxmlc: $FLEX_HOME/bin/mxmlc or PATH
if [ -n "${{FLEX_HOME:-}}" ]; then
  MXMLC="$FLEX_HOME/bin/mxmlc"
  SDK_HOME="$FLEX_HOME"
elif command -v mxmlc >/dev/null 2>&1; then
  MXMLC="$(command -v mxmlc)"
  SDK_HOME="$(cd "$(dirname "$MXMLC")/.." && pwd)"
else
  echo "mxmlc not found. Install Apache Flex SDK 4.16.1 and set FLEX_HOME to its directory, or put mxmlc on PATH." >&2
  exit 1
fi

if [ -n "${{JAVA_HOME:-}}" ]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

export PLAYERGLOBAL_HOME="${{PLAYERGLOBAL_HOME:-$SDK_HOME/frameworks/libs/player}}"
OUT="$ROOT/../../src/tests"
mkdir -p "$OUT"

"$MXMLC" \\
  -target-player=27.0 \\
  -swf-version=16 \\
  -static-link-runtime-shared-libraries=true \\
  -debug=false \\
  -omit-trace-statements=false \\
  -default-background-color 0x102A4C \\
  -default-size {width} {height} \\
  -source-path "$ROOT" \\
  -source-path "$ROOT/../framework" \\
  -output "$OUT/{name}.swf" \\
  "$ROOT/{name}.as"
echo "wrote $OUT/{name}.swf"
"""


def main() -> int:
    parser = argparse.ArgumentParser(description="Create a new AwayFL AS3 test and compile it with mxmlc.")
    parser.add_argument("name", help="Test and AS3 document class name (e.g. ScrollRectGrid)")
    parser.add_argument("--tags", required=True, help="Comma-separated lowercase feature tags (e.g. shapes,stage_rendering)")
    parser.add_argument("--as", dest="as_version", type=int, default=3, choices=[3], help="ActionScript version (default: 3; mxmlc compiles AS3)")
    parser.add_argument("--no-build", action="store_true", help="Skip running build.sh")
    parser.add_argument("--force", action="store_true", help="Overwrite existing test files")
    parser.add_argument("--width", type=int, default=DEFAULT_WIDTH, help=f"Stage width in pixels, written to [SWF] and mxmlc -default-size (default: {DEFAULT_WIDTH})")
    parser.add_argument("--height", type=int, default=DEFAULT_HEIGHT, help=f"Stage height in pixels, written to [SWF] and mxmlc -default-size (default: {DEFAULT_HEIGHT})")
    parser.add_argument("--json", action="store_true", help="Output machine-readable JSON result")
    args = parser.parse_args()

    name = args.name.strip()
    if not NAME_RE.match(name):
        msg = f"Invalid test name '{name}': must be a valid AS3 identifier (letters, digits, underscore; cannot start with digit)."
        if args.json:
            print(json.dumps({"ok": False, "error": msg}))
        else:
            print(msg, file=sys.stderr)
        return 2

    tags = [t.strip() for t in args.tags.split(",") if t.strip()]
    if not tags or not all(TAG_RE.match(t) for t in tags):
        msg = f"Invalid --tags '{args.tags}': provide one or more lowercase slug tags (a-z, 0-9, _, -)."
        if args.json:
            print(json.dumps({"ok": False, "error": msg}))
        else:
            print(msg, file=sys.stderr)
        return 2

    source_dir = TEST_SOURCES / name
    test_dir = TESTS_DIR / name
    swf_path = SRC_TESTS / f"{name}.swf"

    if args.width <= 0 or args.height <= 0:
        msg = f"Invalid stage size {args.width}x{args.height}: --width and --height must be positive integers."
        if args.json:
            print(json.dumps({"ok": False, "error": msg}))
        else:
            print(msg, file=sys.stderr)
        return 2

    if not args.force and (source_dir.exists() or swf_path.exists()):
        msg = f"Test '{name}' already exists (pass --force to overwrite)."
        if args.json:
            print(json.dumps({"ok": False, "error": msg}))
        else:
            print(msg, file=sys.stderr)
        return 2

    source_dir.mkdir(parents=True, exist_ok=True)
    test_dir.mkdir(parents=True, exist_ok=True)
    SRC_TESTS.mkdir(parents=True, exist_ok=True)

    as_path = source_dir / f"{name}.as"
    build_sh_path = source_dir / "build.sh"
    settings_path = test_dir / "settings.json"

    as_path.write_text(render_as3(name, args.width, args.height), encoding="utf-8")
    build_sh_path.write_text(render_build_sh(name, args.width, args.height), encoding="utf-8")
    build_sh_path.chmod(build_sh_path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)

    settings = {
        "onlyTraces": False,
        "snapShotFrames": 2,
        "stopRecAfterFrame": 3,
        "tags": tags,
    }
    settings_path.write_text(json.dumps(settings, indent="\t") + "\n", encoding="utf-8")

    built = False
    compiler_output = ""
    if not args.no_build:
        proc = subprocess.run(
            ["bash", str(build_sh_path)],
            cwd=str(source_dir),
            capture_output=True,
            text=True,
        )
        compiler_output = (proc.stdout + proc.stderr).strip()
        if proc.returncode != 0:
            result = {
                "ok": False,
                "error": f"mxmlc build failed (exit {proc.returncode})",
                "swf": name,
                "sourcePath": str(as_path.relative_to(ROOT)),
                "compilerOutput": compiler_output,
                "settings": settings,
            }
            if args.json:
                print(json.dumps(result))
            else:
                print(result["error"], file=sys.stderr)
                if compiler_output:
                    print(compiler_output, file=sys.stderr)
            return proc.returncode
        built = True

    result = {
        "ok": True,
        "swf": name,
        "sourcePath": str(as_path.relative_to(ROOT)),
        "buildScript": str(build_sh_path.relative_to(ROOT)),
        "swfPath": str(swf_path.relative_to(ROOT)),
        "built": built,
        "compilerOutput": compiler_output,
        "settings": settings,
    }
    if args.json:
        print(json.dumps(result))
    else:
        print(f"Created test '{name}' ({', '.join(tags)})")
        print(f"  source:   {result['sourcePath']}")
        print(f"  settings: tests/{name}/settings.json")
        if built:
            print(f"  swf:      {result['swfPath']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

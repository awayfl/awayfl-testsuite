#!/bin/bash
# Build PixelBenderSamplingTest.swf with Apache Flex mxmlc
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

if [ -n "${FLEX_HOME:-}" ]; then
  MXMLC="$FLEX_HOME/bin/mxmlc"
  SDK_HOME="$FLEX_HOME"
elif command -v mxmlc >/dev/null 2>&1; then
  MXMLC="$(command -v mxmlc)"
  SDK_HOME="$(cd "$(dirname "$MXMLC")/.." && pwd)"
else
  echo "mxmlc not found. Install Apache Flex SDK 4.16.1 and set FLEX_HOME to its directory, or put mxmlc on PATH." >&2
  exit 1
fi

if [ -n "${JAVA_HOME:-}" ]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

export PLAYERGLOBAL_HOME="${PLAYERGLOBAL_HOME:-$SDK_HOME/frameworks/libs/player}"
OUT="$ROOT/../../src/tests"
mkdir -p "$OUT"
# Assemble .pba fixtures if pbjasm.py is available (pre-assembled .pbj files are committed)
if [ -n "${PBJASM:-}" ] && [ -f "$PBJASM" ]; then
  python3 "$PBJASM" "$ROOT/sample_near.pba" -o "$ROOT/sample_near.pbj"
  python3 "$PBJASM" "$ROOT/sample_lin.pba" -o "$ROOT/sample_lin.pbj"
  python3 "$PBJASM" "$ROOT/sample_multi.pba" -o "$ROOT/sample_multi.pbj"
  python3 "$PBJASM" "$ROOT/sample_mask_g.pba" -o "$ROOT/sample_mask_g.pbj"
  python3 "$PBJASM" "$ROOT/sample_mask_ba.pba" -o "$ROOT/sample_mask_ba.pbj"
fi

"$MXMLC" \
  -target-player=27.0 \
  -swf-version=27 \
  -static-link-runtime-shared-libraries=true \
  -debug=false \
  -omit-trace-statements=false \
  -default-background-color 0x202020 \
  -default-size 256 256 \
  -source-path "$ROOT" \
  -output "$OUT/PixelBenderSamplingTest.swf" \
  "$ROOT/PixelBenderSamplingTest.as"
echo "wrote $OUT/PixelBenderSamplingTest.swf"

#!/bin/bash
# Build PixelBenderOpcodesMathTest.swf with Apache Flex mxmlc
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
  python3 "$PBJASM" "$ROOT/arith_a.pba" -o "$ROOT/arith_a.pbj"
  python3 "$PBJASM" "$ROOT/arith_b.pba" -o "$ROOT/arith_b.pbj"
  python3 "$PBJASM" "$ROOT/arith_c.pba" -o "$ROOT/arith_c.pbj"
  python3 "$PBJASM" "$ROOT/arith_d.pba" -o "$ROOT/arith_d.pbj"
  python3 "$PBJASM" "$ROOT/trig_a.pba" -o "$ROOT/trig_a.pbj"
  python3 "$PBJASM" "$ROOT/exp_a.pba" -o "$ROOT/exp_a.pbj"
  python3 "$PBJASM" "$ROOT/vec_a.pba" -o "$ROOT/vec_a.pbj"
  python3 "$PBJASM" "$ROOT/vec_b.pba" -o "$ROOT/vec_b.pbj"
  python3 "$PBJASM" "$ROOT/mat_a.pba" -o "$ROOT/mat_a.pbj"
  python3 "$PBJASM" "$ROOT/conv_a.pba" -o "$ROOT/conv_a.pbj"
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
  -output "$OUT/PixelBenderOpcodesMathTest.swf" \
  "$ROOT/PixelBenderOpcodesMathTest.as"
echo "wrote $OUT/PixelBenderOpcodesMathTest.swf"

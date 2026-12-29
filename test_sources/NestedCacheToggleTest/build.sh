#!/bin/bash
# Build NestedCacheToggleTest.swf with Apache Flex mxmlc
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

"$MXMLC" \
  -target-player=27.0 \
  -swf-version=16 \
  -static-link-runtime-shared-libraries=true \
  -debug=false \
  -omit-trace-statements=false \
  -default-background-color 0x2266BB \
  -default-size 990 390 \
  -source-path "$ROOT" \
  -output "$OUT/NestedCacheToggleTest.swf" \
  "$ROOT/NestedCacheToggleTest.as"
echo "wrote $OUT/NestedCacheToggleTest.swf"

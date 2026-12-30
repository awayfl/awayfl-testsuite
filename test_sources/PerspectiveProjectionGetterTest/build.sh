#!/bin/bash
# Build PerspectiveProjectionGetterTest.swf with Apache Flex mxmlc
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

# Resolve mxmlc: $FLEX_HOME/bin/mxmlc or PATH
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
  -default-background-color 0x102A4C \
  -default-size 800 300 \
  -source-path "$ROOT" \
  -source-path "$ROOT/../framework" \
  -output "$OUT/PerspectiveProjectionGetterTest.swf" \
  "$ROOT/PerspectiveProjectionGetterTest.as"
echo "wrote $OUT/PerspectiveProjectionGetterTest.swf"

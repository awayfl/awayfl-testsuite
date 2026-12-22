#!/bin/bash
# Build HairlinePositionsDraw.swf with Apache Flex mxmlc
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
# mxmlc: $FLEX_HOME/bin/mxmlc if FLEX_HOME is set, otherwise mxmlc from PATH
if [ -n "${FLEX_HOME:-}" ]; then
  MXMLC="$FLEX_HOME/bin/mxmlc"
  SDK_HOME="$FLEX_HOME"
else
  MXMLC="$(command -v mxmlc || true)"
  SDK_HOME="$([ -n "$MXMLC" ] && cd "$(dirname "$MXMLC")/.." && pwd || true)"
fi
if [ -z "$MXMLC" ] || [ ! -f "$MXMLC" ]; then
  echo "mxmlc not found. Install Apache Flex SDK 4.16.1 and set FLEX_HOME to its directory, or put mxmlc on PATH." >&2
  exit 1
fi
[ -n "${JAVA_HOME:-}" ] && export PATH="$JAVA_HOME/bin:$PATH"
export PLAYERGLOBAL_HOME="${PLAYERGLOBAL_HOME:-$SDK_HOME/frameworks/libs/player}"
OUT="$ROOT/../../../src/tests/lines"
mkdir -p "$OUT"

"$MXMLC" \
  -target-player=27.0 \
  -swf-version=16 \
  -static-link-runtime-shared-libraries=true \
  -compiler.external-library-path="$PLAYERGLOBAL_HOME/27.0/playerglobal.swc" \
  -compiler.library-path="$SDK_HOME/frameworks/libs" \
  -debug=false \
  -omit-trace-statements=false \
  -default-background-color 0xFFFFFF \
  -source-path "$ROOT" \
  -output "$OUT/HairlinePositionsDraw.swf" \
  "$ROOT/HairlinePositionsDraw.as"
echo "wrote $OUT/HairlinePositionsDraw.swf"

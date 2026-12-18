#!/bin/bash
# Build ChildOrder.swf with Apache Flex mxmlc
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
FLEX_HOME="${FLEX_HOME:-/workspace/scratch/sdks/apache-flex-sdk-4.16.1-bin}"
if [ -z "${JAVA_HOME:-}" ] && [ -x /workspace/jre/bin/java ]; then
  export JAVA_HOME=/workspace/jre
fi
[ -n "${JAVA_HOME:-}" ] && export PATH="$JAVA_HOME/bin:$PATH"
export PLAYERGLOBAL_HOME="${PLAYERGLOBAL_HOME:-$FLEX_HOME/frameworks/libs/player}"
OUT="$ROOT/../../../src/tests/display_list"
mkdir -p "$OUT"

"$FLEX_HOME/bin/mxmlc" \
  -target-player=27.0 \
  -swf-version=16 \
  -static-link-runtime-shared-libraries=true \
  -debug=false \
  -omit-trace-statements=false \
  -default-background-color 0xFFFFFF \
  -source-path "$ROOT" \
  -output "$OUT/ChildOrder.swf" \
  "$ROOT/ChildOrder.as"
echo "wrote $OUT/ChildOrder.swf"

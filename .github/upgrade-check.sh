#!/usr/bin/env bash
# Scratch: build with today's lmdb, switch to another version, build again on the same cache.
set -uo pipefail
build() {
  local begin=$SECONDS
  npm run build:preview >"build-$1.log" 2>&1
  local code=$?
  echo "$1: exit $code after $((SECONDS - begin)) s, $(find public -name '*.html' | wc -l) html pages" | tee -a "$GITHUB_STEP_SUMMARY"
  [ "$code" = 0 ] || { tail -40 "build-$1.log"; exit 1; }
}
npm ls lmdb | grep -o 'lmdb@[^ ]*' | sort | uniq -c | tee -a "$GITHUB_STEP_SUMMARY"
build old
ls -la .cache/data .cache/caches-lmdb 2>/dev/null | head -12
npm pkg set "overrides.lmdb=$LMDB"
npm install --no-audit --no-fund >install.log 2>&1 || { tail -30 install.log; exit 1; }
npm ls lmdb | grep -o 'lmdb@[^ ]*' | sort | uniq -c | tee -a "$GITHUB_STEP_SUMMARY"
build new
build again
grep -i -E "cache|delet" build-new.log | head -8

#!/usr/bin/env bash
# Scratch: start the development site, wait for it and fetch one page.
set -uo pipefail
npx gatsby clean >/dev/null 2>&1
npm run develop:lite >develop.log 2>&1 &
pid=$!
state=timeout
for _ in $(seq 1 180); do
  sleep 5
  if curl -sf -o page.html http://localhost:8000/ && grep -qi "<html" page.html; then
    state=ok
    break
  fi
  if ! kill -0 "$pid" 2>/dev/null; then
    state=exited
    break
  fi
done
echo "develop: $state, page of $(wc -c <page.html 2>/dev/null || echo 0) bytes" | tee -a "$GITHUB_STEP_SUMMARY"
tail -15 develop.log
[ "$state" = ok ]

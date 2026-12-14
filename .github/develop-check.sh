#!/usr/bin/env bash
# Scratch: start the development site, wait for it and fetch two pages.
set -uo pipefail
set -m # the site gets a process group of its own, so a signal to it doesn't end this script
trap 'echo "got SIGTERM after ${SECONDS}s"' TERM
npm run develop:lite >develop.log 2>&1 </dev/null &
pid=$!
state=timeout
until [ "$SECONDS" -gt 2900 ]; do
  sleep 5
  if [ "$(uname)" = Linux ] && [ $((SECONDS % 30)) -lt 5 ]; then free -m | awk -v t="$SECONDS" '/^Mem/{printf "%ss used %s MB free %s MB\n", t, $3, $7}'; fi
  if curl -sf -m 120 -o page.html http://localhost:8000/ && grep -qi "<html" page.html; then
    state=ok
    break
  fi
  if ! kill -0 "$pid" 2>/dev/null; then
    wait "$pid"
    state="exited with $?"
    break
  fi
done
echo "develop: $state after ${SECONDS}s, page of $(wc -c <page.html 2>/dev/null || echo 0) bytes" | tee -a "$GITHUB_STEP_SUMMARY"
if [ "$state" = ok ]; then
  curl -s -m 300 -o page-data.json -w "page-data: %{http_code}, %{size_download} bytes\n" http://localhost:8000/page-data/index/page-data.json | tee -a "$GITHUB_STEP_SUMMARY"
  sleep 20
  kill -0 "$pid" 2>/dev/null && echo "still running after 20 s" | tee -a "$GITHUB_STEP_SUMMARY"
fi
echo "--- end of develop.log"
tail -40 develop.log
kill -TERM -- "-$pid" 2>/dev/null
[ "$state" = ok ]

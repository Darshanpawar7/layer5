#!/usr/bin/env bash
# Scratch script: start the preview build again and again, up to the end of
# "source and transform nodes". When one attempt gets stuck, record what every
# process was doing and stop.
set -uo pipefail

attempts="${ATTEMPTS:-12}"
limit="${LIMIT:-150}"
out="$PWD/hunt-out"
mkdir -p "$out"
sudo sysctl -w kernel.yama.ptrace_scope=0 >/dev/null

tree() { # every process below $1, itself included
  local p
  echo "$1"
  for p in $(pgrep -P "$1" 2>/dev/null); do tree "$p"; done
}

dump() {
  local dir="$1" pid="$2" p
  mkdir -p "$dir"
  ps -eo pid,ppid,stat,etimes,time,rss,nlwp,args --forest >"$dir/ps.txt"
  for p in $(tree "$pid"); do
    [ "$(cat "/proc/$p/comm" 2>/dev/null)" = "bash" ] && continue
    {
      echo "== $p $(tr '\0' ' ' <"/proc/$p/cmdline" | cut -c1-300)"
      grep -E 'State|Threads|VmRSS|ctxt' "/proc/$p/status"
      echo "-- cpu ticks: $(cut -d' ' -f14,15 "/proc/$p/stat")"
      sleep 3
      echo "-- cpu ticks, 3 s later: $(cut -d' ' -f14,15 "/proc/$p/stat")"
      for t in /proc/"$p"/task/*; do
        echo "$(basename "$t") $(cat "$t/comm") $(sudo cat "$t/wchan") $(grep State "$t/status" | cut -f2)"
      done
      echo "-- open files of interest"
      sudo ls -l "/proc/$p/fd" 2>/dev/null | grep -E 'lmdb|mdb|\.cache|inotify|pipe|socket' | awk '{print $9, $10, $11}' | head -60
    } >"$dir/proc-$p.txt" 2>&1
    sudo timeout 90 gdb -p "$p" -batch -ex 'set pagination off' -ex 'thread apply all bt 40' >"$dir/gdb-$p.txt" 2>&1
    kill -USR2 "$p" 2>/dev/null
    sleep 2
  done
}

hung=0
for i in $(seq 1 "$attempts"); do
  rm -rf .cache public
  log="$out/attempt-$i.log"
  mkdir -p "$out/report-$i"
  begin=$(date +%s)
  NODE_OPTIONS="--report-on-signal --report-signal=SIGUSR2 --report-dir=$out/report-$i" \
    PATH_PREFIX=pr-preview/pr-1 GATSBY_SITE_URL=https://layer5io.github.io GATSBY_PREVIEW=true \
    setsid npm run build:preview -- ${EXTRA_ARGS:-} >"$log" 2>&1 &
  pid=$!
  state=hung
  for _ in $(seq 1 "$limit"); do
    sleep 1
    if grep -q "success source and transform nodes" "$log"; then
      state=ok
      break
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      state=exited
      break
    fi
  done
  echo "attempt $i: $state after $(($(date +%s) - begin)) s"
  if [ "$state" = hung ]; then
    hung=1
    dump "$out/stuck-$i" "$pid"
  fi
  pkill -KILL -f '[r]un-gatsby.js'
  pkill -KILL -f '[n]ode_modules/.bin/gatsby'
  pkill -KILL -f '[n]ode_modules/gatsby'
  kill -KILL -- "-$pid" 2>/dev/null
  wait "$pid" 2>/dev/null
  rmdir "$out/report-$i" 2>/dev/null
  [ "$hung" = 1 ] && break
done

echo "hung=$hung after $i attempts" | tee -a "$GITHUB_STEP_SUMMARY"
exit "$hung"

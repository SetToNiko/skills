#!/usr/bin/env bash
# Prints a text progress bar for a long task. Start it with the Monitor tool: each output line is one event.
#
# Usage: progress.sh <log> [--pid <pid>] [--stall <seconds>] [--label <text>]
#
# The task writes these lines to <log>:
#   PROGRESS <done> <total> [<label>]   one line for each unit of work (a page, a file, an item)
#   DONE [<text>]                        the task is complete
#   FAIL [<text>]                        the task failed
# Output:
#   - a bar at each 5% change: "<label> [#########...........] 45% 150/330 <label of the last line>"
#   - without PROGRESS lines (unknown total): "<label> running 1m30s" every 30 seconds
#   - one last line: "<label> complete", "<label> FAILED: <text>", "<label> STALLED: ...", or
#     "<label> ENDED without DONE" (the process of --pid stopped, and the log has no DONE line)
# Exit codes: 0 complete, 1 failed, stalled, or ended without DONE.

set -uo pipefail

log="" pid="" stall=300 label="Task"
while [ $# -gt 0 ]; do
  case "$1" in
    --pid) pid="$2"; shift 2 ;;
    --stall) stall="$2"; shift 2 ;;
    --label) label="$2"; shift 2 ;;
    *) log="$1"; shift ;;
  esac
done
[ -n "$log" ] || { echo "ERROR: give the log file." >&2; exit 2; }

start=$(date +%s)
last_step=-1 last_change=$start last_tick=$start last_size=-1

bar() {
  local pct=$1 n=$(( $1 / 5 ))
  printf '%s%s' "$(printf '%*s' "$n" '' | tr ' ' '#')" "$(printf '%*s' $(( 20 - n )) '' | tr ' ' '.')"
}

while true; do
  now=$(date +%s)
  if [ -f "$log" ]; then
    if grep -q '^DONE' "$log"; then echo "$label complete ($(( now - start ))s)"; exit 0; fi
    if line=$(grep '^FAIL' "$log" | tail -n 1) && [ -n "$line" ]; then echo "$label FAILED: ${line#FAIL }"; exit 1; fi
    size=$(wc -c < "$log")
    [ "$size" != "$last_size" ] && { last_size=$size; last_change=$now; }
    p=$(grep '^PROGRESS' "$log" | tail -n 1)
    if [ -n "$p" ]; then
      read -r _ done total item <<< "$p"
      if [ "${total:-0}" -gt 0 ] 2>/dev/null; then
        pct=$(( done * 100 / total )); [ "$pct" -gt 100 ] && pct=100
        step=$(( pct / 5 ))
        if [ "$step" != "$last_step" ]; then
          echo "$label [$(bar "$pct")] $pct% $done/$total ${item:-}"
          last_step=$step
        fi
      fi
    fi
  fi
  if [ "$last_step" -lt 0 ] && [ $(( now - last_tick )) -ge 30 ]; then
    e=$(( now - start )); echo "$label running $(( e / 60 ))m$(( e % 60 ))s"; last_tick=$now
  fi
  if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
    sleep 1
    if [ -f "$log" ] && grep -q '^DONE' "$log"; then echo "$label complete ($(( $(date +%s) - start ))s)"; exit 0; fi
    echo "$label ENDED without DONE. Read the output of the task."; exit 1
  fi
  if [ $(( now - last_change )) -ge "$stall" ] && [ "$last_size" -ge 0 ]; then
    echo "$label STALLED: no change in the log for ${stall}s"; exit 1
  fi
  sleep 2
done

#!/usr/bin/env bash
# Runs a number of bot matches, some of them side by side. Ctrl+C or kill stops it early.
# Watch them at /sims/ on the live site.
#   tools/sims.sh            40 matches, 4 at a time, Normal against Normal
#   tools/sims.sh 100 6 2 1  100 matches, 6 at a time, blue plays Hard and red Normal (0 Easy, 1 Normal, 2 Hard)
#   REAL=1 tools/sims.sh     at the speed of a real match, not as fast as the machine can
# The page can play back every match of the last run. The next run clears them.
# It plays a copy of the working tree as it is at the start.
set -euo pipefail
cd "$(dirname "$0")/.."
total="${1:-40}"
places="${2:-4}"
blue="${3:-1}"
red="${4:-1}"
mkdir -p builds/sims/live builds/sims/replays
exec 9>builds/sims.lock
flock -n 9 || { echo "Simulated matches are already running" >&2; exit 1; }
clear_live() { rm -f builds/sims/live/*.json builds/sims/live/*.new builds/sims/replays/*.part; }
cp tools/sims/index.html builds/sims/
clear_live
rm -f builds/sims/replays/*.gz
: >builds/sims/live/results.txt
echo 0 >builds/sims/live/started.txt
echo "{\"total\": $total}" >builds/sims/live/run.json
finished=""
work="$(mktemp -d)"
stop() {
  trap - EXIT INT TERM
  kill $(jobs -p) 2>/dev/null || true
  wait 2>/dev/null || true
  # After the last match the page still shows how it all ended.
  [ -n "$finished" ] || clear_live
  rm -rf "${work:?}"
}
trap stop EXIT
trap 'exit 0' INT TERM
git ls-files -co --exclude-standard -z | tar --null --ignore-failed-read -T - -cf - 2>/dev/null | tar -x -C "$work"
if ! { godot --headless --path "$work" --import && godot --headless --path "$work" --script res://tests/build_game.gd; } >builds/sims.log 2>&1; then
  echo "The build failed. See builds/sims.log" >&2
  exit 1
fi
speed=(--fixed-fps 30)
[ -n "${REAL:-}" ] && speed=()
# The number of the next match. Those side by side take turns.
next() {
  (
    flock 8
    local number=$(($(cat builds/sims/live/started.txt) + 1))
    [ "$number" -gt "$total" ] || echo "$number" >builds/sims/live/started.txt
    echo "$number"
  ) 8>"$work/turn.lock"
}
place() {
  local game="" number tape
  trap - EXIT
  trap 'kill "$game" 2>/dev/null; exit 0' INT TERM
  while number="$(next)" && [ "$number" -le "$total" ]; do
    tape="builds/sims/replays/$number"
    SIM_FEED="$PWD/builds/sims/live/$1" SIM_NUMBER="$number" SIM_REPLAY="$PWD/$tape.part" nice -n 15 godot --headless --path "$work" "${speed[@]}" --script res://tests/bot_duel.gd -- "$blue" "$red" >"$work/$1.log" 2>&1 </dev/null &
    game=$!
    wait "$game" || true
    gzip -c "$tape.part" >"$tape.gz" || true
    rm -f "$tape.part"
    echo "$(sed -n 's/^RESULT //p' "$work/$1.log" | grep . || echo "failed 0 0 0") $number" >>builds/sims/live/results.txt
    # Time to read how it ended.
    sleep 5
  done
}
for i in $(seq "$places"); do place "$i" 9>&- & done
echo "$total matches, $places at a time. Watch them at /sims/"
wait
finished=yes

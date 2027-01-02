#!/usr/bin/env bash
# Runs every test, then lists the ones that failed. Exits 1 if any did.
set -uo pipefail
cd "$(dirname "$0")/.."
if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi
failed=()
run() {
  echo "== $1"
  # A test whose script breaks off never quits.
  timeout 600 godot --headless --path . "${@:2}" || failed+=("$1")
}
godot --headless --path . --import || exit 1
godot --headless --path . --script res://tests/build_game.gd || exit 1
for name in stage0 stage1 stage2 stage3 stage4 stage5 stage6 legible controls touch bridge bridge_worker \
    pipe settings possess sight air storm arms mlrs trench economy forge humvee drive squad feedback rts orders ai auth_off busy dig neck route scenery woods bot bot_raid bot_plan bot_guard operator clock mic base belt hills ponds ramp supply ceremony visor flash reserve seats queue volley bullet ram charge duo weather bot_weather bot_human pace haul build_ride bot_haul traffic weak gunner field; do
  run "$name" --fixed-fps 120 --script "res://tests/test_$name.gd"
done
# Stands in for a folder with the programs. The test has its own in their place.
run voice --fixed-fps 120 --script res://tests/test_voice.gd -- --voice=/nowhere
run host_leave --script res://tests/host_leave.gd
# These two log in to a real auth-me service, so they need its accounts.
if [ -n "${AUTH_TEST_EMAIL:-}" ]; then
  run stage8 --fixed-fps 120 --script res://tests/test_stage8.gd -- --auth
  run host_heads --script res://tests/host_heads.gd -- --auth
else
  echo "SKIPPED stage8 and host_heads: AUTH_TEST_EMAIL is not set"
fi
run main --quit-after 60
if [ ${#failed[@]} -gt 0 ]; then
  echo "FAILED: ${failed[*]}"
  exit 1
fi
echo "ALL STAGES PASS"

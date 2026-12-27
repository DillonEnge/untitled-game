#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi
godot --headless --path . --import
godot --headless --path . --script res://tests/build_game.gd
for stage in 0 1 2 3 4 5 6 7; do
  godot --headless --path . --fixed-fps 120 --script "res://tests/test_stage${stage}.gd"
done
godot --headless --path . --fixed-fps 120 --script res://tests/test_legible.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_controls.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_touch.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_bridge.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_bridge_worker.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_pipe.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_settings.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_possess.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_sight.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_arms.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_mortar.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_forge.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_ai.gd
godot --headless --path . --script res://tests/host_leave.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_auth_off.gd
godot --headless --path . --fixed-fps 120 --script res://tests/test_stage8.gd -- --auth
godot --headless --path . --script res://tests/host_heads.gd -- --auth
godot --headless --path . --quit-after 60
echo "ALL STAGES PASS"

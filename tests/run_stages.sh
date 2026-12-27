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
for stage in 0 1 2 3 4 5 6 7 8; do
  godot --headless --path . --fixed-fps 120 --script "res://tests/test_stage${stage}.gd"
done
godot --headless --path . --script res://tests/host_heads.gd
godot --headless --path . --quit-after 60
echo "ALL STAGES PASS"

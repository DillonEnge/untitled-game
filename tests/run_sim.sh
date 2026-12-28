#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --path . --import
godot --headless --path . --script res://tests/build_game.gd
# Normal timing. --fixed-fps 120 freezes the guest's held keys and yaw.
godot --headless --path . --script res://tests/sim_host.gd

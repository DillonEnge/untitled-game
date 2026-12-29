#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
sculta="$root/tools/sculta/sculta"
src="$root/assets/sculta"
for name in table glass base soldier helmet hard_hat head eye neck body deposit pickup bridge pipe pipe_pump pipe_tap pipe_burst pipe_joint forge still heart heart_box cable dome gun tracer rain building tree trench mlrs mlrs_pod rocket humvee pond rail lamp lamp_hood hall spectator ruin wreck crater wire grave bones hedgehog flame grass bush stump; do
  # Sculta's GLB export is already Y-up. Converting again lays every mesh on its side.
  "$sculta" eval --scene --out "$src/${name}.glb" "$src/${name}.sculta"
done
echo "SCULTA ASSETS OK"

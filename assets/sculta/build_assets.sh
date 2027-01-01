#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
sculta="$root/tools/sculta/sculta"
src="$root/assets/sculta"
for name in table glass base soldier claws arms cab helm moon moon_arm arms_box helmet hard_hat visor head eye neck body pelvis upper_arm forearm hand thigh shin arm mic deposit pickup bridge pipe pipe_pump pipe_tap pipe_burst pipe_joint pipe_ramp forge terminal conveyor still heart heart_box heart_fluid cable dome gun tracer rain building tree trench mlrs mlrs_pod rocket interceptor humvee rail lamp lamp_hood hall spectator rubble ingot shell_crate crater flame grass bush stump; do
  # Sculta's GLB export is already Y-up. Converting again lays every mesh on its side.
  "$sculta" eval --scene --out "$src/${name}.glb" "$src/${name}.sculta"
done
echo "SCULTA ASSETS OK"

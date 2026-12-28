#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
sculta="$root/tools/sculta/sculta"
src="$root/assets/sculta"
for name in table glass base soldier head head_eyes head_pupils deposit pickup river bridge pipe machine heart heart_box cable dome gun tracer rain building tree cloud trench mortar shell humvee; do
  # Sculta's GLB export is already Y-up. Converting again lays every mesh on its side.
  "$sculta" eval --scene --out "$src/${name}.glb" "$src/${name}.sculta"
done
echo "SCULTA ASSETS OK"

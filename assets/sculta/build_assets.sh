#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
sculta="$root/tools/sculta/sculta"
src="$root/assets/sculta"
for name in table glass base soldier head deposit river machine heart heart_box cable dome missile rain; do
  "$sculta" eval --scene --out "/tmp/${name}_z.glb" "$src/${name}.sculta"
  "$sculta" convert --from-up z --to-up y "/tmp/${name}_z.glb" -o "$src/${name}.glb"
done
echo "SCULTA ASSETS OK"

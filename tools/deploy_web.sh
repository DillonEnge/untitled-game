#!/usr/bin/env bash
# Exports the web build and puts it live: tools/serve_web.py serves builds/web, and reads docs/ directly.
#   tools/deploy_web.sh        what is in the working tree now
#   tools/deploy_web.sh REF    one commit, for example HEAD
# The old build stays live until the new one is complete, and is then kept in builds/web.old.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p builds
exec 9>builds/deploy_web.lock
flock 9
work="$(mktemp -d)"
trap 'rm -rf "$work" builds/web.new' EXIT
if [ $# -gt 0 ]; then
  git archive "$1" | tar -x -C "$work"
else
  git ls-files -co --exclude-standard -z | tar --null --ignore-failed-read -T - -cf - 2>/dev/null | tar -x -C "$work"
fi
rm -rf builds/web.new
mkdir builds/web.new
log=builds/deploy_web.log
if ! {
  godot --headless --path "$work" --import &&
    godot --headless --path "$work" --script res://tests/build_game.gd &&
    godot --headless --path "$work" --export-release Web "$PWD/builds/web.new/index.html"
} >"$log" 2>&1; then
  echo "WEB DEPLOY FAILED, the old build is still live. See $log" >&2
  exit 1
fi
for file in index.html index.js index.wasm index.pck purr-game.js; do
  if [ ! -s "builds/web.new/$file" ]; then
    echo "WEB DEPLOY FAILED, the export has no $file. The old build is still live. See $log" >&2
    exit 1
  fi
done
# The page that shows simulated matches, see tools/sims.sh. It is a link, so a deploy does not break into the matches that run.
mkdir -p builds/sims/live
cp tools/sims/index.html builds/sims/
ln -s ../sims builds/web.new/sims
rm -rf builds/web.old
if [ -e builds/web ]; then mv builds/web builds/web.old; fi
mv builds/web.new builds/web
echo "WEB DEPLOY OK"

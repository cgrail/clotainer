#!/bin/bash
# Builds the app, quits clotainer, replaces /Applications/clotainer.app and starts it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=/Applications/clotainer.app
new=/Applications/.clotainer.new.app
old=/Applications/.clotainer.old.app
log="$PWD/DerivedData/install.log"

if [ "${1:-}" != replace ]; then
  scripts/build-app.sh Release
  # The copy is on the same disk, so the replacement is only a rename.
  rm -rf "$new"
  ditto DerivedData/Build/Products/Release/clotainer.app "$new"
  codesign --verify --deep --strict "$new"
  echo "clotainer quits now and starts again. Log: $log"
  # This script can run in a terminal of clotainer, which ends with the app. So the rest runs on its own.
  nohup "$PWD/scripts/install-app.sh" replace >"$log" 2>&1 </dev/null &
  exit
fi

if ! scripts/quit-app.sh; then
  echo "clotainer did not quit, so the installed version stays."
  rm -rf "$new"
  exit 1
fi

rm -rf "$old"
if [ -e "$app" ]; then mv "$app" "$old"; fi
if ! mv "$new" "$app"; then
  if [ -e "$old" ]; then mv "$old" "$app"; fi
  exit 1
fi
rm -rf "$old"
open "$app"
echo "Installed $app"

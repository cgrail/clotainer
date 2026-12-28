#!/bin/bash
# Asks each running copy of clotainer to quit like ⌘Q, so it stops its containers. Fails when one still runs after one minute.
set -euo pipefail

id=de.grails.clotainer
running="$(osascript -l JavaScript - "$id" <<'JS'
ObjC.import('AppKit')
function run([id]) {
  const apps = () => $.NSRunningApplication.runningApplicationsWithBundleIdentifier(id)
  const first = apps()
  for (let i = 0; i < first.count; i++) first.objectAtIndex(i).terminate
  for (let i = 0; i < 120 && apps().count > 0; i++) $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.5))
  return apps().count
}
JS
)"
[ "$running" = 0 ]

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

kscreen-doctor() {
  if [[ $1 == --json ]]; then
    echo "$outputs"
  else
    echo "$1"
  fi
}

apply_scale() { source modules/display.sh; }

check() {
  outputs="{\"outputs\":[$1]}"
  local actual
  actual=$(apply_scale)
  [[ $actual == "$2" ]]
}

panel='{"name":"eDP-1","connected":true,"scale":1}'
monitor='{"name":"DP-2","connected":true,"scale":1,"currentModeId":"1","modes":[{"id":"1","size":{"width":3840,"height":2160}}]}'
DISPLAY_RULE='{"connector":"eDP-1","scale":1.7}'
check "$panel,$monitor" output.eDP-1.scale.1.7
check "$monitor" ""
check "${panel/scale\":1/scale\":1.7}" ""
DISPLAY_RULE='{"resolution":"3840x2160","scale":2}'
check "$monitor" output.DP-2.scale.2
check "$monitor,${monitor/DP-2/DP-3}" ""
check "${monitor/true/false}" ""
check "${monitor/3840/1920}" ""
check "$panel,$monitor" output.DP-2.scale.2
DISPLAY_RULE='{"scale":2}'
check "$monitor" ""
echo "Display matching and scale checks passed"

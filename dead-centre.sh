#!/bin/bash
# center-laptop.sh
# Places the MacBook's built-in display exactly centred beneath an external monitor.
# Requires: displayplacer  (brew install displayplacer)

set -euo pipefail

if ! command -v displayplacer >/dev/null 2>&1; then
  echo "displayplacer not found. Install it with:  brew install displayplacer"
  exit 1
fi

list=$(displayplacer list)

# Find the persistent id of the built-in (laptop) screen
builtin_id=$(awk '
  /^Persistent screen id:/ { id = $4 }
  /^Type:/ && tolower($0) ~ /built ?in/ { print id; exit }
' <<<"$list")

if [ -z "$builtin_id" ]; then
  echo "Couldn't find the built-in display. Is the lid open?"
  exit 1
fi

# The last line of `displayplacer list` is a command that recreates the current layout.
current=$(grep '^displayplacer ' <<<"$list" | tail -1)

laptop=""
external=""
count=0
while IFS= read -r cfg; do
  count=$((count + 1))
  if grep -qF "id:$builtin_id" <<<"$cfg"; then
    laptop="$cfg"
  else
    external="$cfg"
  fi
done < <(grep -o '"[^"]*"' <<<"$current" | tr -d '"')

if [ "$count" -ne 2 ] || [ -z "$laptop" ] || [ -z "$external" ]; then
  echo "This script expects exactly two displays (laptop + one monitor). Found $count."
  exit 1
fi

res()    { sed -E 's/.*res:([0-9]+)x([0-9]+).*/\1 \2/' <<<"$1"; }
origin() { sed -E 's/.*origin:\((-?[0-9]+),(-?[0-9]+)\).*/\1 \2/' <<<"$1"; }
set_origin() { sed -E "s/origin:\([^)]*\)/origin:($2,$3)/" <<<"$1"; }

read -r W H <<<"$(res "$external")"
read -r L _ <<<"$(res "$laptop")"
read -r ox oy <<<"$(origin "$external")"

# Whichever display is "main" must stay at (0,0); position the other relative to it.
if [ "$ox" = "0" ] && [ "$oy" = "0" ]; then
  # Monitor is main: put the laptop underneath, centred.
  x=$(( (W - L) / 2 ))
  y=$H
  laptop=$(set_origin "$laptop" "$x" "$y")
  echo "Monitor ${W}x${H} is main -> laptop origin ($x,$y)"
else
  # Laptop is main: put the monitor above, centred.
  x=$(( -(W - L) / 2 ))
  y=$(( -H ))
  laptop=$(set_origin "$laptop" 0 0)
  external=$(set_origin "$external" "$x" "$y")
  echo "Laptop is main -> monitor origin ($x,$y)"
fi

displayplacer "$external" "$laptop"
echo "Done."

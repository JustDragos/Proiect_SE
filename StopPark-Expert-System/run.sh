#!/usr/bin/env bash
# Run one scenario: ./run.sh 3      (default 1)
# Same as (batch "go") in CLIPS, but picks the scenario without editing PERCEPT-MANAGER.clp.
set -e
cd "$(dirname "$0")"
N="${1:-1}"
[ -d "percepts/scene$N" ] || { echo "no scenario $N" >&2; exit 1; }
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
# (reset) puts globals back to their initial value, so bind the folder after it
sed "s|^(run |(set-current-module PERCEPT-MANAGER)\n(bind ?*perceptsDir* \"./percepts/scene$N/\")\n(set-current-module MAIN)\n(run |" go > "$TMP"
echo "(exit)" >> "$TMP"
"${CLIPS:-clips}" -f2 "$TMP" < /dev/null

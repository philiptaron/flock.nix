#!/usr/bin/env bash
# start-output [NODE] starts a PipeWire output, if it is suspended, with a moment of silence, so
# that a receiver on it locks on before anything else plays: the output whose node.name is NODE,
# or the default one. Once started, an output that never suspends keeps the receiver locked.
#
# $SILENCE comes from package.nix.
set -euo pipefail

output=${1:-}
# WirePlumber takes a few seconds after the session starts to set up the sound cards, so it looks
# for the output for up to $wait seconds. Unless one is named, the output is the one chosen as the
# default, default.configured.audio.sink, or until that one is set up, default.audio.sink.
wait=20
deadline=$((SECONDS + wait))
while :; do
  sink=$(pw-dump | jq -r --arg output "$output" '
    (first(.[]
      | select(.type == "PipeWire:Interface:Metadata" and .props."metadata.name" == "default")
      | .metadata) // []) as $default
    | (if $output != "" then $output
      else first($default[] | select(.key == "default.configured.audio.sink") | .value.name)
        // first($default[] | select(.key == "default.audio.sink") | .value.name)
        // "" end) as $name
    | first(.[] | select(.info.props?."node.name" == $name and $name != "")
      | "\(.info.props."node.name")\t\(.info.state)")
    // empty')
  if [[ -n $sink ]]; then
    break
  elif ((SECONDS >= deadline)); then
    echo "start-output: no ${output:-default output} after ${wait}s" >&2
    exit 1
  fi
  sleep 0.05
done
IFS=$'\t' read -r name state <<<"$sink"
if [[ $state == suspended ]]; then
  pw-play --target "$name" "$SILENCE"
fi

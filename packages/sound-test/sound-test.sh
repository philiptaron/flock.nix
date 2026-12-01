# sound-test plays the sound theme's "front left" and "front right", each on its own channel of the
# default output, and listens for them on a microphone: the webcam's, or the first source whose
# description matches the pattern given. Each passes if its loudest moment on the microphone is
# well above the loudest moment of the background noise heard first.
#
# $SOUNDS, the sound theme's directory, comes from package.nix.

pattern=${1:-C920}
# How far above the background a sound has to be heard, in dB.
margin=10

dump=$(pw-dump)
source=$(jq -r --arg pattern "$pattern" '
  first(.[] | .info.props? // {} | select(."media.class" == "Audio/Source" and
    ((."node.description" // "") | test($pattern; "i")))) // empty
  | "\(."node.name")\t\(."node.description")"' <<<"$dump")
if [[ -z $source ]]; then
  echo "sound-test: no microphone matches \"$pattern\"" >&2
  exit 2
fi
IFS=$'\t' read -r source_name source_description <<<"$source"

sink_name=$(jq -r '
  first(.[] | select(.type == "PipeWire:Interface:Metadata" and .props."metadata.name" == "default")
    | .metadata[] | select(.key == "default.audio.sink") | .value.name) // empty' <<<"$dump")
sink_description=$(jq -r --arg name "$sink_name" '
  first(.[] | .info.props? // {} | select(."node.name" == $name) | ."node.description") // $name' \
  <<<"$dump")

echo "Playing on $sink_description, listening on $source_description."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# record FILE COMMAND...: records the microphone to FILE while COMMAND runs, with a little more on
# either side, for the stream to start and for the sound to arrive through the speakers.
record() {
  local file=$1
  shift
  pw-record --target "$source_name" --rate 48000 --channels 1 "$file" &
  local recorder=$!
  sleep 0.3
  "$@"
  sleep 0.5
  kill -INT "$recorder"
  wait "$recorder" || true
}

# loudest FILE: the loudest 50 ms of FILE, in dB below full scale.
loudest() {
  sox "$1" -n stats 2>&1 | awk '/^RMS Pk dB/ { print ($4 == "-inf" ? -200 : $4) }'
}

record "$tmp/background.wav" sleep 1
background=$(loudest "$tmp/background.wav")
printf '%-12s %7.1f dB\n' "background" "$background"

failed=0
for channel in FL:front-left FR:front-right; do
  position=${channel%%:*}
  name=${channel#*:}
  record "$tmp/$name.wav" pw-play --channel-map="$position" "$SOUNDS/audio-channel-$name.oga"
  heard=$(loudest "$tmp/$name.wav")
  if awk -v h="$heard" -v b="$background" -v m="$margin" 'BEGIN { exit !(h >= b + m) }'; then
    verdict=heard
  else
    verdict="NOT HEARD"
    failed=1
  fi
  printf '%-12s %7.1f dB  %+6.1f dB  %s\n' "$name" "$heard" "$(awk -v h="$heard" -v b="$background" 'BEGIN { print h - b }')" "$verdict"
done

if ((failed)); then
  echo "FAIL: not every sound was heard at least $margin dB above the background."
  exit 1
fi
echo "PASS"

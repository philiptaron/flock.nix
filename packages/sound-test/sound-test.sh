# sound-test plays the sound theme's "front left" and "front right", each on its own channel of the
# default output, and listens for them on a microphone: the webcam's, or the first source whose
# description matches the pattern given. Each passes if its loudest moment on the microphone is
# well above the loudest moment of the background noise heard first.
#
# It prints what it heard, and since it may be started from the launcher, with nowhere to print,
# says how it went in a notification too, whose header says whether it passed: a critical one when
# it fails.
#
# $SOUNDS, the sound theme's directory, comes from package.nix.

pattern=${1:-C920}
# How far above the background a sound has to be heard, in dB.
margin=10

# What the notification says of each sound, a line apiece.
results=""

# notify VERDICT URGENCY SUMMARY [BODY]: says how it went on the desktop, with "Sound test VERDICT"
# for the header.
notify() {
  notify-send --app-name "Sound test $1" --icon sound-test --urgency "$2" "$3" "${4-}" || true
}

# fail SUMMARY [BODY]: says it failed in a critical notification, and exits.
fail() {
  notify failed critical "$@"
  exit 1
}

# Run soon after login, this may be what starts PipeWire, and WirePlumber takes a couple of seconds
# after that to set up the sound cards. So it looks for the microphone and the default output until
# both are there, for up to $wait seconds. The output is the one chosen as the default,
# default.configured.audio.sink: until that one is set up, WirePlumber makes whichever output is
# there the default, default.audio.sink, for the moment.
wait=10
deadline=$((SECONDS + wait))
while :; do
  dump=$(pw-dump)
  source=$(jq -r --arg pattern "$pattern" '
    first(.[] | .info.props? // {} | select(."media.class" == "Audio/Source" and
      ((."node.description" // "") | test($pattern; "i")))) // empty
    | "\(."node.name")\t\(."node.description")\t\(."node.nick" // ."node.description")"' <<<"$dump")
  sink_name=$(jq -r '
    (first(.[]
      | select(.type == "PipeWire:Interface:Metadata" and .props."metadata.name" == "default")
      | .metadata) // []) as $default
    | (first($default[] | select(.key == "default.configured.audio.sink") | .value.name)
      // first($default[] | select(.key == "default.audio.sink") | .value.name)
      // "") as $name
    | first(.[] | select(.info.props?."node.name" == $name and $name != "")
      | .info.props."node.name")
    // empty' <<<"$dump")
  if [[ -n $source && -n $sink_name ]] || ((SECONDS >= deadline)); then
    break
  fi
  sleep 0.25
done
if [[ -z $source ]]; then
  echo "sound-test: no microphone matches \"$pattern\" after ${wait}s" >&2
  fail "No microphone matches \"$pattern\" after ${wait}s."
fi
if [[ -z $sink_name ]]; then
  echo "sound-test: no default output after ${wait}s" >&2
  fail "No default output after ${wait}s."
fi
# The nick is the device's name without its profile's, such as "HD Pro Webcam C920" for "HD Pro
# Webcam C920 Analog Stereo", short enough for the notification.
IFS=$'\t' read -r source_name source_description source_nick <<<"$source"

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
  record "$tmp/$name.wav" pw-play --target "$sink_name" --channel-map="$position" \
    "$SOUNDS/audio-channel-$name.oga"
  heard=$(loudest "$tmp/$name.wav")
  if awk -v h="$heard" -v b="$background" -v m="$margin" 'BEGIN { exit !(h >= b + m) }'; then
    verdict=heard
  else
    verdict="NOT HEARD"
    failed=1
  fi
  above=$(awk -v h="$heard" -v b="$background" 'BEGIN { printf "%+.1f", h - b }')
  printf '%-12s %7.1f dB  %6s dB  %s\n' "$name" "$heard" "$above" "$verdict"
  results+="${results:+$'\n'}${name/-/ }: $verdict, $above dB"
done

if ((failed)); then
  echo "FAIL: not every sound was heard at least $margin dB above the background."
  fail "Listening on $source_nick" "$results"
fi
echo PASS
notify passed normal "Listening on $source_nick" "$results"

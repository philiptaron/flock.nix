# login-sound starts the default output with the login chime, listens for it on a microphone (the
# webcam's, or the first source whose description matches the pattern given), and says how long
# after the output's stream started the chime was first heard. For an output to an S/PDIF receiver,
# that is how long the receiver took to lock on to the signal and unmute. The chime starts with an
# oboe's A alone, which the receiver swallows while it locks on; it is what's listened for. The
# rest of the chime comes in after the receiver has locked on, so it is heard whole.
#
# It times only an output whose stream it starts, one still suspended, as the output is at login:
# if something else started it first, there is no lock to time.
#
# The times come from the kernel. ALSA records when each stream started, as trigger_time in the
# PCM's status under /proc/asound, the output's and the microphone's alike, so a moment in the
# recording is placed against the output's start to within a PipeWire quantum or so.
#
# $CHIME comes from package.nix.
pattern=${1:-C920}
# How far above the background the chime has to be heard, in dB.
margin=10
# PipeWire may start with the session, and WirePlumber takes a few seconds after that to set up the
# sound cards, so it looks for the output and the microphone for up to $wait seconds. The output is
# the one chosen as the default, default.configured.audio.sink: until that one is set up,
# WirePlumber makes whichever output is there the default, default.audio.sink, for the moment.
wait=20
deadline=$((SECONDS + wait))
while :; do
  dump=$(pw-dump)
  sink=$(jq -r '
    (first(.[]
      | select(.type == "PipeWire:Interface:Metadata" and .props."metadata.name" == "default")
      | .metadata) // []) as $default
    | (first($default[] | select(.key == "default.configured.audio.sink") | .value.name)
      // first($default[] | select(.key == "default.audio.sink") | .value.name)
      // "") as $name
    | first(.[] | select(.info.props?."node.name" == $name and $name != "")
      | .info.state as $state | .info.props
      | "\(."node.name")\t\($state)\t\(."api.alsa.pcm.card" // "")\t\(."api.alsa.path" // "")")
    // empty' <<<"$dump")
  source=$(jq -r --arg pattern "$pattern" '
    first(.[] | .info.props? // {} | select(."media.class" == "Audio/Source" and
      ((."node.description" // "") | test($pattern; "i"))))
    | "\(."node.name")\t\(."api.alsa.pcm.card" // "")\t\(."api.alsa.path" // "")"
    // empty' <<<"$dump")
  if [[ -n $sink && -n $source ]] || ((SECONDS >= deadline)); then
    break
  fi
  sleep 0.05
done
if [[ -z $sink ]]; then
  echo "login-sound: no default output after ${wait}s" >&2
  exit 1
fi
IFS=$'\t' read -r sink_name sink_state sink_card sink_path <<<"$sink"
if [[ $sink_state != suspended ]]; then
  echo "The output, $sink_name, was already $sink_state, so there's no lock to time."
  pw-play --target "$sink_name" "$CHIME"
  exit 0
fi
if [[ -z $source ]]; then
  echo "No microphone matches \"$pattern\" after ${wait}s, so the chime isn't timed."
  pw-play --target "$sink_name" "$CHIME"
  exit 0
fi
IFS=$'\t' read -r source_name source_card source_path <<<"$source"

# trigger CARD PATH DIRECTION: when the stream of the PCM that PipeWire opened as PATH
# ("hw:Audio,2", "front:1") on CARD started, in seconds, from its status; DIRECTION is p or c.
# Nothing, if PATH doesn't name the PCM that way or it isn't open.
trigger() {
  local device=0 status
  if [[ $2 =~ ,([0-9]+)$ ]]; then
    device=${BASH_REMATCH[1]}
  fi
  status=/proc/asound/card$1/pcm$device$3/sub0/status
  if [[ -r $status ]]; then
    awk '/^trigger_time:/ { print $2 }' "$status"
  fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pw-record --target "$source_name" --rate 48000 --channels 1 "$tmp/heard.wav" &
recorder=$!
# The background, heard before the chime. The microphone's stream starts about 90 ms after the
# recorder does, which leaves the rest of this for the background.
sleep 0.25
pw-play --target "$sink_name" "$CHIME"
heard_from=$(trigger "$source_card" "$source_path" c)
played_from=$(trigger "$sink_card" "$sink_path" p)
kill -INT "$recorder"
wait "$recorder" || true
if [[ -z $heard_from || -z $played_from ]]; then
  echo "When the streams of $sink_name and $source_name started isn't known," \
    "so the chime wasn't timed."
  exit 0
fi
# How far into the recording the output started, in seconds.
offset=$(awk -v played="$played_from" -v heard="$heard_from" 'BEGIN { print played - heard }')

# Every 10 ms of what was heard, through a band around the oboe's 440 Hz: the background is the
# loudest of them before the output started, and the chime is first heard in the first after that
# which is $margin dB louder. How loud the oboe was is its loudest 10 ms before the bassoons come
# in, $alone seconds into the chime.
alone=0.7
result=$(sox "$tmp/heard.wav" -t dat - sinc 380-500 | awk -v offset="$offset" -v margin="$margin" \
  -v alone="$alone" '
  NR > 2 { w = int($1 / 0.01); sum[w] += $2 * $2; count[w]++ }
  END {
    start = int(offset / 0.01)
    if (start < 5) { print "early"; exit }
    background = 1e-6
    for (w = 0; w < start; w++)
      if (count[w] && sqrt(sum[w] / count[w]) > background) background = sqrt(sum[w] / count[w])
    for (w = start; w in count; w++) {
      level = sqrt(sum[w] / count[w])
      if (onset == "" && level > background * 10 ^ (margin / 20)) onset = w
      if (onset != "" && (w < start + alone / 0.01 || w == onset) && level > loudest) loudest = level
    }
    if (onset == "") print "none"
    else printf "%d %d\n", (onset * 0.01 - offset) * 1000, 20 * log(loudest / background) / log(10)
  }')
case $result in
early)
  echo "The output started before the microphone heard the background, so the chime wasn't timed."
  ;;
none)
  echo "The chime was never heard on $source_name: the receiver on $sink_name didn't lock on." >&2
  ;;
*)
  read -r after loudness <<<"$result"
  echo "The chime was first heard ${after} ms after $sink_name started," \
    "its oboe peaking ${loudness} dB above the background."
  ;;
esac

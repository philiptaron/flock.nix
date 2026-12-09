#!/usr/bin/env bash
# login-chime plays the login chime straight to an ALSA output, for a greeter. Given a microphone,
# it also listens for the chime there, and says how long after the output's stream started it was
# first heard. For an output to an S/PDIF receiver, that is how long the receiver took to lock on
# to the signal and unmute. The chime starts with an oboe's A alone, which the receiver swallows
# while it locks on; it is what's listened for. The rest of the chime comes in after the receiver
# has locked on, so it is heard whole.
#
#   --card CARD         the ALSA card to play on, by its id (as in /proc/asound/cards)
#   --device DEVICE     the card's PCM device to play on; 0 by default
#   --control CONTROL   an ALSA control on the card to switch on first, as amixer cset takes it,
#                       such as one the card's UCM files switch on for that device; repeatable
#   --volume VOLUME     play the chime at VOLUME, as wpctl takes it (1.0 is 100%, on a cubic scale)
#   --microphone CARD   listen on the ALSA card CARD's first PCM device
#
# It plays to ALSA rather than through a sound server: PipeWire drops a card as soon as its user
# can't open it any more, as when a login moves the sound devices' ACLs from the greeter to the
# session, cutting the chime off, while a stream already open on the card plays on.
#
# The times come from the kernel. ALSA records when each stream started, as trigger_time in the
# PCM's status under /proc/asound, the output's and the microphone's alike, so a moment in the
# recording is placed against the output's start to within a period or so.
#
# $CHIME comes from package.nix.
set -euo pipefail

usage() {
  echo "usage: login-chime --card CARD [--device DEVICE] [--control CONTROL]..." \
    "[--volume VOLUME] [--microphone CARD]" >&2
  exit 2
}
card=
device=0
controls=()
volume=
microphone=
while (($#)); do
  (($# >= 2)) || usage
  case $1 in
  --card) card=$2 ;;
  --device) device=$2 ;;
  --control) controls+=("$2") ;;
  --volume) volume=$2 ;;
  --microphone) microphone=$2 ;;
  *) usage ;;
  esac
  shift 2
done
[[ -n $card ]] || usage

pcm=hw:CARD=$card,DEV=$device
status=/proc/asound/$card/pcm${device}p/sub0/status
heard_status=/proc/asound/$microphone/pcm0c/sub0/status

# usable CARD DEVICE DIRECTION: whether the PCM DEVICE of the card with id CARD is there, and can
# be opened, once udev has given its device node to whoever is at the seat; DIRECTION is p or c.
usable() {
  local number
  number=$(readlink "/proc/asound/$1" 2>/dev/null) || return 1
  [[ -r /dev/snd/pcmC${number#card}D$2$3 && -w /dev/snd/pcmC${number#card}D$2$3 ]]
}

# The cards come up a few seconds into the boot, around when the greeter does, so it waits for
# them for up to $wait seconds.
wait=20
deadline=$((SECONDS + wait))
until usable "$card" "$device" p && { [[ -z $microphone ]] || usable "$microphone" 0 c; }; do
  if ((SECONDS >= deadline)); then
    break
  fi
  sleep 0.05
done
if ! usable "$card" "$device" p; then
  echo "login-chime: no $pcm after ${wait}s" >&2
  exit 1
fi
if [[ $(<"$status") != closed ]]; then
  echo "$pcm is already open, so the chime doesn't play."
  exit 0
fi

for control in "${controls[@]}"; do
  amixer -q -c "$card" cset "$control" on
done

play() {
  if [[ -n $volume ]]; then
    sox -q "$CHIME" -t wav - vol "$(awk -v volume="$volume" 'BEGIN { print volume ^ 3 }')" |
      aplay -q -D "$pcm" -
  else
    aplay -q -D "$pcm" "$CHIME"
  fi
}

if [[ -z $microphone ]]; then
  play
  exit 0
fi
if ! usable "$microphone" 0 c; then
  echo "There's no microphone $microphone after ${wait}s, so the chime isn't timed."
  play
  exit 0
fi

# trigger STATUS: when the stream whose status is STATUS started, in seconds, if it is running.
trigger() {
  awk '/^state:/ { state = $2 } /^trigger_time:/ { time = $2 }
    END { if (state == "RUNNING") print time }' "$1" 2>/dev/null || true
}

# The recording is raw, since arecord, stopped, leaves a WAV file's length unwritten.
tmp=$(mktemp -d)
arecord -q -D "plughw:CARD=$microphone,DEV=0" -t raw -f S16_LE -r 48000 -c 1 "$tmp/heard.raw" \
  2>"$tmp/arecord.log" &
recorder=$!
trap 'kill -INT "$recorder" 2>/dev/null || true; rm -rf "$tmp"' EXIT
# The background, heard before the chime.
sleep 0.25
play &
player=$!
played_from=
for _ in $(seq 100); do
  played_from=$(trigger "$status")
  if [[ -n $played_from ]]; then
    break
  fi
  sleep 0.01
done
heard_from=$(trigger "$heard_status")
wait "$player"
kill -INT "$recorder"
wait "$recorder" || true
if [[ -z $heard_from || -z $played_from ]]; then
  echo "When the streams of $pcm and $microphone started isn't known, so the chime wasn't timed."
  cat "$tmp/arecord.log" >&2
  exit 0
fi
# How far into the recording the output started, in seconds.
offset=$(awk -v played="$played_from" -v heard="$heard_from" 'BEGIN { print played - heard }')

# Every 10 ms of what was heard, through a band around the oboe's 440 Hz: the background is the
# loudest of them before the output started, and the chime is first heard in the first after that
# which is $margin dB louder. How loud the oboe was is its loudest 10 ms before the bassoons come
# in, $alone seconds into the chime.
margin=10
alone=0.7
result=$(sox -t raw -e signed -b 16 -r 48000 -c 1 "$tmp/heard.raw" -t dat - sinc 380-500 | awk -v offset="$offset" -v margin="$margin" \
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
  echo "The chime was never heard on $microphone: the receiver on $pcm didn't lock on." >&2
  ;;
*)
  read -r after loudness <<<"$result"
  echo "The chime was first heard ${after} ms after $pcm started," \
    "its oboe peaking ${loudness} dB above the background."
  ;;
esac

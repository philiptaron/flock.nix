#!/usr/bin/env bash
# login-chime plays the login chime straight to an ALSA output, for a greeter.
#
#   --card CARD         the ALSA card to play on, by its id (as in /proc/asound/cards)
#   --device DEVICE     the card's PCM device to play on; 0 by default
#   --control CONTROL   an ALSA control on the card to switch on first, as amixer cset takes it,
#                       such as one the card's UCM files switch on for that device; repeatable
#   --volume VOLUME     play the chime at VOLUME, as wpctl takes it (1.0 is 100%, on a cubic scale)
#
# It plays to ALSA rather than through a sound server: PipeWire drops a card as soon as its user
# can't open it any more, as when a login moves the sound devices' ACLs from the greeter to the
# session, cutting the chime off, while a stream already open on the card plays on.
#
# $CHIME comes from package.nix.
set -euo pipefail

usage() {
  echo "usage: login-chime --card CARD [--device DEVICE] [--control CONTROL]..." \
    "[--volume VOLUME]" >&2
  exit 2
}
card=
device=0
controls=()
volume=
while (($#)); do
  (($# >= 2)) || usage
  case $1 in
  --card) card=$2 ;;
  --device) device=$2 ;;
  --control) controls+=("$2") ;;
  --volume) volume=$2 ;;
  *) usage ;;
  esac
  shift 2
done
[[ -n $card ]] || usage

pcm=hw:CARD=$card,DEV=$device
status=/proc/asound/$card/pcm${device}p/sub0/status

# usable CARD DEVICE: whether the playback PCM DEVICE of the card with id CARD is there, and can be
# opened, once udev has given its device node to whoever is at the seat.
usable() {
  local number
  number=$(readlink "/proc/asound/$1" 2>/dev/null) || return 1
  [[ -r /dev/snd/pcmC${number#card}D$2p && -w /dev/snd/pcmC${number#card}D$2p ]]
}

# The card comes up a few seconds into the boot, around when the greeter does, so it waits for it
# for up to $wait seconds.
wait=20
deadline=$((SECONDS + wait))
until usable "$card" "$device"; do
  if ((SECONDS >= deadline)); then
    break
  fi
  sleep 0.05
done
if ! usable "$card" "$device"; then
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

if [[ -n $volume ]]; then
  sox -q "$CHIME" -t wav - vol "$(awk -v volume="$volume" 'BEGIN { print volume ^ 3 }')" |
    aplay -q -D "$pcm" -
else
  aplay -q -D "$pcm" "$CHIME"
fi

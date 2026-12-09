# ghostty-layout: open a Ghostty window of tabs, each split into a left and a right pane, where each
# pane is a zmx session on a remote host, created in its directory if it doesn't exist yet.
#
#   ghostty-layout open <layout>
#   ghostty-layout pane <host> <dir> <session>
#   ghostty-layout pane --left|--right <app id> <host> <dir> [<host> <dir>]...
#
# A layout is $XDG_CONFIG_HOME/ghostty-layout/<layout>, one tab per line, `<host> <dir>`, with <dir>
# under the remote home directory; blank lines and lines starting with # are skipped. The tab's
# panes are the zmx sessions <basename of dir>-p1 (left) and <basename of dir>-p2 (right), titled
# <host>:<dir>.
#
# Each layout is its own Ghostty instance, a single-instance GTK application with the app ID
# io.github.philiptaron.GhosttyLayout.<layout>, so its window is told apart from other Ghostty
# windows, by Canoe among others, and it quits after its window closes. While it runs, opening the
# layout again does nothing.
#
# The opener asks the instance over D-Bus for a window whose command is the first tab's left pane,
# given the rest of the layout. Each pane knows its own surface from GHOSTTY_SURFACE_ID. A left pane
# splits off its right pane with Ghostty's `app.new-split` action (a patch in packages/ghostty),
# handing it the rest of the layout; the right pane opens the next tab beside itself with
# `app.new-tab`. Ghostty starts a surface's command only once the surface is drawn, so the next tab,
# which takes the window, waits for the right pane to be running; a left pane opening it would leave
# its split undrawn and never started. The instance puts new tabs at the end, so they come in the
# layout's order.

die() {
  printf 'ghostty-layout: %s\n' "$*" >&2
  exit 1
}

# GApplication's object path for an app ID: dots become slashes, dashes underscores.
object_path() {
  local path="/$1"
  path=${path//./\/}
  printf '%s' "${path//-/_}"
}

# Hosts, directories and sessions go into GVariant text and remote shell commands unquoted, so they
# are kept to characters that need no quoting in either.
check_word() {
  [[ $2 =~ ^[A-Za-z0-9._/-]+$ ]] || die "$1 '$2' may only have letters, digits and . _ / -"
}

# One of the application's org.gtk.Actions.
activate() {
  local id=$1 action=$2 parameter=$3
  gdbus call --session --dest "$id" --object-path "$(object_path "$id")" \
    --method org.gtk.Actions.Activate "$action" "$parameter" '{}' >/dev/null
}

# A GVariant array of strings, from words check_word let through.
strv() {
  local out="" word
  for word; do out+="${out:+, }'$word'"; done
  printf '[%s]' "$out"
}

# The arguments Ghostty takes to run one of a tab's panes, --left or --right: the tab's <host> <dir>
# first, then the rest of the layout.
pane_args() {
  local self=$1 side=$2 id=$3 host=$4 dir=$5
  shift 3
  strv "--title=$host:$dir" -e "$self" pane "$side" "$id" "$@"
}

# Run in a pane of a tab: a left pane splits off the right, and a right pane opens the next tab.
# Then each attaches to its session.
layout_pane() {
  local side=$1 id=$2 host=$3 dir=$4 self ok=0
  check_word host "$host"
  check_word directory "$dir"
  (($# % 2 == 0)) || die "the tabs after this one should be <host> <dir> pairs"
  self=$(readlink -f "$0")

  if [[ ! ${GHOSTTY_SURFACE_ID:-} =~ ^0x[0-9a-f]+$ ]]; then
    printf 'ghostty-layout: not in a Ghostty surface, so the layout stops here\n' >&2
  elif [[ $side == --left ]]; then
    shift 2
    activate "$id" new-split \
      "[<(uint64 $GHOSTTY_SURFACE_ID, 'right', $(pane_args "$self" --right "$id" "$@"))>]" || ok=$?
  elif (($# > 4)); then
    shift 4
    activate "$id" new-tab \
      "[<(uint64 $GHOSTTY_SURFACE_ID, $(pane_args "$self" --left "$id" "$@"))>]" || ok=$?
  fi
  ((ok == 0)) || printf 'ghostty-layout: the layout stops here, as Ghostty refused\n' >&2

  if [[ $side == --left ]]; then
    pane "$host" "$dir" "${dir##*/}-p1"
  else
    pane "$host" "$dir" "${dir##*/}-p2"
  fi
}

# Attach to the zmx session on the host, made in ~/<dir> if it's new. When ssh fails, the connection
# dropped or never came up, so offer to connect again rather than close.
#
# The session's shell keeps the SSH_AUTH_SOCK it started with, but each connection forwards the
# agent to a socket of its own that goes away with it. So the session is given a link,
# $XDG_RUNTIME_DIR/zmx-agent/<session>, as its SSH_AUTH_SOCK, and each connection to it points the
# link at its own socket. Commands that are already running in the session reach the new agent too.
pane() {
  local host=$1 dir=$2 session=$3 status agent remote
  check_word host "$host"
  check_word directory "$dir"
  check_word session "$session"

  # $agent is expanded on the host; check_word keeps $session free of anything that needs quoting.
  agent="\${XDG_RUNTIME_DIR:-\$HOME/.ssh}/zmx-agent/$session"
  remote="if [ -S \"\$SSH_AUTH_SOCK\" ]; then"
  remote+=" mkdir -p -m 700 \"\${XDG_RUNTIME_DIR:-\$HOME/.ssh}/zmx-agent\""
  remote+=" && ln -sfn \"\$SSH_AUTH_SOCK\" \"$agent\" && export SSH_AUTH_SOCK=\"$agent\"; fi"
  remote+="; cd ~/$dir && exec zmx attach $session"

  while true; do
    status=0
    ssh -t "$host" "$remote" || status=$?
    ((status != 0)) || exit 0
    printf '\n[ssh to %s exited with %d; Enter connects again, Ctrl-D closes]\n' "$host" "$status"
    read -r || exit 0
  done
}

open_layout() {
  local layout=$1 file id self host rdir rest
  check_word layout "$layout"
  [[ $layout != */* ]] || die "layout '$layout' may not have a /"
  file="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty-layout/$layout"
  [[ -r $file ]] || die "no layout at $file"

  local -a tabs=()
  while read -r host rdir rest || [[ -n ${host:-} ]]; do
    [[ -n $host && $host != \#* ]] || continue
    [[ -n $rdir && -z ${rest:-} ]] || die "$file: '$host $rdir ${rest:-}' should be '<host> <dir>'"
    rdir=${rdir#\~/}
    check_word host "$host"
    check_word directory "$rdir"
    tabs+=("$host" "$rdir")
  done <"$file"
  ((${#tabs[@]} > 0)) || die "$file has no tabs"

  id="io.github.philiptaron.GhosttyLayout.$layout"
  self=$(readlink -f "$0")

  if [[ $(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.NameHasOwner "$id") == "(true,)" ]]; then
    printf 'ghostty-layout: %s is already open\n' "$layout" >&2
    exit 0
  fi

  setsid -f ghostty \
    --class="$id" \
    --gtk-single-instance=true \
    --initial-window=false \
    --quit-after-last-window-closed=true \
    --window-new-tab-position=end \
    </dev/null >/dev/null 2>&1
  gdbus wait --session --timeout 15 "$id" || die "Ghostty didn't come up as $id"

  activate "$id" new-window-command "[<@as $(pane_args "$self" --left "$id" "${tabs[@]}")>]"
}

case "${1:-}" in
open)
  (($# == 2)) || die "usage: ghostty-layout open <layout>"
  open_layout "$2"
  ;;
pane)
  case "${2:-}" in
  --left | --right)
    (($# >= 5)) || die "usage: ghostty-layout pane --left|--right <app id> <host> <dir> [<host> <dir>]..."
    shift
    layout_pane "$@"
    ;;
  *)
    (($# == 4)) || die "usage: ghostty-layout pane <host> <dir> <session>"
    shift
    pane "$@"
    ;;
  esac
  ;;
*)
  die "usage: ghostty-layout open <layout> | pane <host> <dir> <session>"
  ;;
esac

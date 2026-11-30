# screenshot region|screen|window
#
# Takes a screenshot with wayshot, saves it in ~/Pictures/Screenshots under GNOME's name for it,
# copies it to the clipboard, and says so in a notification. Clicking the notification opens the
# screenshot in the program xdg-open picks for it.

mode=${1:-region}
dir=${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots
mkdir -p "$dir"
file="$dir/Screenshot From $(date '+%Y-%m-%d %H-%M-%S').png"

# wayshot sends its own notification unless --silent, but clicking it opens the folder, not the
# screenshot. With --clipboard it leaves a process behind to offer the image until it's replaced.
wayshot=(wayshot --silent --clipboard "$file")

case $mode in
  # Drag out a region over a frozen screen. -g goes last: it takes an optional value.
  region) "${wayshot[@]}" -g || exit 0 ;;
  # The process left behind for the clipboard keeps wayshot's output open, so its errors go to a
  # file: a pipe would never close.
  screen)
    errors=$(mktemp)
    trap 'rm -f "$errors"' EXIT
    if ! "${wayshot[@]}" 2>"$errors"; then
      notify-send --app-name=Screenshot --urgency=critical "Screenshot failed" "$(<"$errors")"
      exit 1
    fi
    ;;
  # wayshot's own window chooser needs a terminal, so pick the window with fuzzel. Escape picks
  # nothing.
  window)
    toplevels=$(wayshot --list-toplevels-json)
    index=$(jq -r '.[] | "\(.title) (\(.app_id))"' <<<"$toplevels" |
      fuzzel --dmenu --index --prompt='Window: ') || exit 0
    "${wayshot[@]}" --toplevel "$(jq -r ".[$index].identifier" <<<"$toplevels")" || exit 0
    ;;
  *)
    echo "usage: screenshot region|screen|window" >&2
    exit 2
    ;;
esac

action=$(notify-send --app-name=Screenshot --icon="$file" --action=default=Open --wait \
  "Screenshot taken" "${file##*/}, also on the clipboard")
if [[ $action == default ]]; then
  exec xdg-open "$file"
fi

{ lib, prev }:

prev.gnome-shell.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of gitlab.gnome.org/GNOME/gnome-shell.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    # Adds -Dcalendar_server, to leave out the calendar server and the Evolution Data Server it
    # brings. Nothing here uses calendar events in the shell.
    ./0001-build-Add-an-option-to-not-build-the-calendar-server.patch
  ];
  mesonFlags = old.mesonFlags or [ ] ++ [ (lib.mesonBool "calendar_server" false) ];
  buildInputs =
    let
      isEds = input: lib.getName input == "evolution-data-server";
    in
    assert lib.any isEds old.buildInputs;
    lib.filter (input: !isEds input) old.buildInputs;

  # Notification banners are a fixed 34em, about 50 characters at Noto Sans 10: a phone's worth
  # on a 3840-pixel-wide screen. 56em fits about 90, under a fifth of the width.
  postPatch = old.postPatch or "" + ''
    substituteInPlace data/theme/gnome-shell-sass/widgets/_notifications.scss \
      --replace-fail '$notification_banner_width: 34em;' '$notification_banner_width: 56em;'
  '';
})

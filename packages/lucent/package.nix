# Lucent, a Wayland notification daemon and volume/brightness OSD. It's not in nixpkgs. D-Bus starts
# it for each notification, and it exits once the last one closes, so it costs nothing at idle.
#
# This builds philiptaron/Lucent, a fork whose main branch is the commits we carry on top of
# CPT-Dawn/Lucent's main: Missed Notifications, counted by a Canoe iconlet. `h go
# philiptaron/Lucent` is its clone (`upstream` is CPT-Dawn's). To change Lucent, commit on the
# fork's main and push; to move to upstream's latest, `git rebase upstream/main` there and
# force-push. Then point `rev` here at the fork's main, with `version` the last release and the
# commit's date.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cairo,
  dbus,
  pango,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "lucent";
  version = "2.1.1-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "Lucent";
    rev = "ab4ba8f93f8885bd82946ca044956d2dada5983b";
    hash = "sha256-KkUp0DuJk35+9Pd5WwNcZu9FTuRpzVJwjphC5gm/79w=";
  };

  cargoHash = "sha256-TBxTb+OSjjUDvs0+ZIKkKy07K6q9Tr7ylQJFoTCYC3M=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    cairo
    dbus
    pango
  ];

  # The D-Bus tests run the daemon on a private dbus-daemon. Its --session configuration is looked
  # up in /etc, which the build doesn't have; give it the package's own.
  nativeCheckInputs = [ dbus ];
  preCheck = ''
    substituteInPlace tests/bus.rs \
      --replace-fail '"--session"' '"--config-file=${dbus}/share/dbus-1/session.conf"'
  '';
  # D-Bus answers GetMachineId from /etc/machine-id, which the build doesn't have either.
  checkFlags = [ "--skip=answers_peer_ping_and_get_machine_id" ];

  # D-Bus starts Lucent through this file, which names the binary by its full path.
  postInstall = ''
    install -Dm644 dev.cptdawn.Lucent.service $out/share/dbus-1/services/dev.cptdawn.Lucent.service
    substituteInPlace $out/share/dbus-1/services/dev.cptdawn.Lucent.service \
      --replace-fail "Exec=/usr/bin/lucent" "Exec=$out/bin/lucent"
    install -Dm644 default_config.toml $out/share/doc/lucent/config.toml
  '';

  meta = {
    description = "Wayland notification daemon and volume/brightness OSD that exits when idle";
    homepage = "https://github.com/philiptaron/Lucent";
    changelog = "https://github.com/philiptaron/Lucent/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "lucent";
  };
})

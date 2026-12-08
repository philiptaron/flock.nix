# Lucent, a Wayland notification daemon and volume/brightness OSD. It's not in nixpkgs. D-Bus starts
# it for each notification, and it exits once the last one closes, so it costs nothing at idle.
#
# This builds philiptaron/lucent, a fork carrying our commits on CPT-Dawn/Lucent's main (Missed
# Notifications, counted by a Canoe iconlet, and the sounds notifications ask for, played through
# PipeWire), as overlays/default.nix describes.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cairo,
  dbus,
  pango,
  pipewire,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "lucent";
  version = "2.2.0-unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "lucent";
    rev = "6a4c34e650d73bb8c1dddff6028fbc7b9a531fb0";
    hash = "sha256-w/Wmk1fWvJXXo7t+e3Sb2/lhpbV0anITwXB8Q0jslW0=";
  };

  cargoHash = "sha256-Bh6aa2LwwV678XqTR9sIUf7JiUNM8Dzhg+/uKIL+/oo=";

  # The pipewire crate makes its bindings with bindgen, which needs libclang.
  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    cairo
    dbus
    pango
    pipewire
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
    homepage = "https://github.com/philiptaron/lucent";
    changelog = "https://github.com/philiptaron/lucent/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "lucent";
  };
})

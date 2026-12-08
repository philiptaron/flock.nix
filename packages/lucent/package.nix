# Lucent, a Wayland notification daemon and volume/brightness OSD. It's not in nixpkgs. D-Bus starts
# it for each notification, and it exits once the last one closes, so it costs nothing at idle.
#
# This builds philiptaron/Lucent, a fork carrying our commits on CPT-Dawn/Lucent's main (Missed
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
  version = "2.1.1-unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "Lucent";
    rev = "fe9d8bb84c9a03dc65889db1d53ab4312cab7d89";
    hash = "sha256-yN4i58PHXGI4RP/zGimuFuCa2CldMLOwvQI0JBcqT1A=";
  };

  cargoHash = "sha256-Jia5+eubaEVslvq9F5EKnn5NrzBNq+AyS99p/7lQIB8=";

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
    homepage = "https://github.com/philiptaron/Lucent";
    changelog = "https://github.com/philiptaron/Lucent/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "lucent";
  };
})

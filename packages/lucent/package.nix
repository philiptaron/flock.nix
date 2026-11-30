# Lucent, a Wayland notification daemon and volume/brightness OSD. It's not in nixpkgs. D-Bus starts
# it for each notification, and it exits once the last one closes, so it costs nothing at idle.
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
  version = "2.1.1";

  src = fetchFromGitHub {
    owner = "CPT-Dawn";
    repo = "Lucent";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vpCHoHl2R9p11TS/QkWPVR10ZMpD8ZTaVHfP8gZxn/M=";
  };

  cargoHash = "sha256-w6zhQ3Te6ICmZbonUp1+2kmOexRWSjLHk8VoBljrq20=";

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
    homepage = "https://github.com/CPT-Dawn/Lucent";
    changelog = "https://github.com/CPT-Dawn/Lucent/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "lucent";
  };
})

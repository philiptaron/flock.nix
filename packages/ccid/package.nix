# libccid, pcscd's driver for USB smartcard readers, reporting the readers that wait on the card
# over Varlink, so modules/nixos/yubikey's touch detector can follow them.
#
# While a YubiKey waits for a touch on a smartcard command, it answers with CCID time extensions:
# the first about 200 ms after the command, then one every 290 ms or so. Only pcscd sees them,
# since it holds the USB device. With the patch, libccid reports them on /run/pcscd/ccid-touch:
#
#   varlinkctl call --more --timeout=infinity /run/pcscd/ccid-touch \
#     io.github.philiptaron.CcidTouch.Watch '{}'
{
  lib,
  prev,
  systemdLibs,
}:

prev.ccid.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of LudovicRousseau/CCID.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [ ./0001-Report-readers-waiting-on-the-card-over-Varlink.patch ];
  buildInputs = old.buildInputs ++ [ systemdLibs ];
  mesonFlags = old.mesonFlags ++ [ (lib.mesonEnable "varlink" true) ];
  # Varlink, through libsystemd, is Linux's.
  meta = old.meta // {
    platforms = lib.platforms.linux;
  };
})

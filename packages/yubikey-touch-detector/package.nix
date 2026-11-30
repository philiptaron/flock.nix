# yubikey-touch-detector with a detector that follows the readers this flake's libccid
# (packages/ccid) reports waiting on the card, for Yubico readers, so PIV touches (e.g.
# `age-plugin-yubikey`) get the same notification as FIDO ones.
{ prev }:

prev.yubikey-touch-detector.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of max-baz/yubikey-touch-detector.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-detect-PIV-touches-reported-by-libccid-over-Varlink.patch
  ];
})

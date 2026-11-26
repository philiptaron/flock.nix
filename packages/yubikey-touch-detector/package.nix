# yubikey-touch-detector with a detector that follows the readers this flake's libccid
# (packages/ccid) reports waiting on the card, for Yubico readers, so PIV touches (e.g.
# `age-plugin-yubikey`) get the same notification as FIDO ones.
{ prev }:

prev.yubikey-touch-detector.overrideAttrs (old: {
  # Patches we carry, exported from commits on the piv-varlink branch of the `h` clone of
  # max-baz/yubikey-touch-detector. To change one, or carry them to a new version:
  # 1. `h go max-baz/yubikey-touch-detector` and `git switch piv-varlink`; if that's gone,
  #    `git switch -c piv-varlink ${old.version}` and `git am` the patches here,
  # 2. commit a change, or rebase onto the new version's tag,
  # 3. and export them over the files here with
  #    `git -c format.signoff=false format-patch ${old.version} --no-numbered --zero-commit --no-signature`.
  patches = old.patches or [ ] ++ [
    ./0001-detect-PIV-touches-reported-by-libccid-over-Varlink.patch
  ];
})

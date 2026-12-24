# libsecret runs its tests partly in gjs, which the overlay builds on a SpiderMonkey with a
# different ICU. That changes libsecret, and so everything that takes it, down to azurite and
# Arrow (whose Azure tests fail here) under the font build tools. The tests get nixpkgs' gjs
# instead, which makes this nixpkgs' libsecret, from the cache; nothing links that gjs.
#
# Its passthru.tests are builds with TPM2 support, which claim every platform tpm2-tss has but also
# take tpm2-abrmd, which is only for Linux, so elsewhere they fail to evaluate. They're left out
# there until nixpkgs' libsecret takes tpm2-abrmd only where it's available.
{ lib, prev }:

(prev.libsecret.override {
  gjs = prev.gjs.override { inherit (prev) spidermonkey_140; };
}).overrideAttrs
  (old: {
    passthru = old.passthru // {
      tests = lib.optionalAttrs prev.stdenv.hostPlatform.isLinux old.passthru.tests;
    };
  })

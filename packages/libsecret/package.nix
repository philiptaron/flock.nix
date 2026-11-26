# libsecret runs its tests partly in gjs, which the overlay builds on a SpiderMonkey with a
# different ICU. That changes libsecret, and so everything that takes it, down to azurite and
# Arrow (whose Azure tests fail here) under the font build tools. The tests get nixpkgs' gjs
# instead, which makes this nixpkgs' libsecret, from the cache; nothing links that gjs.
{ prev }:

prev.libsecret.override {
  gjs = prev.gjs.override { inherit (prev) spidermonkey_140; };
}

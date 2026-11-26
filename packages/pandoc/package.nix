# pandoc with the Lua its Haskell `lua` package bundles, compiled in, as upstream builds it.
# nixpkgs links the system's Lua 5.4 instead, the only Lua 5.4 left in the system: hslua binds the
# 5.4 API, so it can't take the 5.5 the rest of the system uses.
{ haskell, prev }:

prev.pandoc.override {
  selectPandocCLI =
    haskellPackages:
    (haskellPackages.extend (
      _: hsPrev: {
        # Without nixpkgs' `-fsystem-lua`, the package builds the copy of Lua it carries.
        lua = haskell.lib.compose.overrideCabal (_: {
          configureFlags = [ ];
          librarySystemDepends = [ ];
        }) hsPrev.lua;
      }
    )).pandoc-cli;
}

# swayimg configured by its source, as suckless programs are, rather than by a Lua script run on
# every start: built without Lua, so no init.lua is read, with flock.nix's defaults compiled in.
# Those show the file's information in a Windows 3.1-style status bar along the bottom, in
# Canoe's font, and open a file with its folder around it.
#
# The first three patches are for upstream: Lua as a build option, a fix for the window flashing
# what's behind it while it's resized, and the status bar. The fourth is ours alone: it changes
# src/defaults.hpp, the configuration, as dwm's config.h would be changed.
{ lib, prev }:

prev.swayimg.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of artemsen/swayimg.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-build-Make-Lua-optional.patch
    ./0002-wayland-Don-t-commit-a-blank-buffer-while-resizing.patch
    ./0003-viewer-Add-a-status-bar.patch
    ./0004-defaults-Show-file-information-in-a-status-bar-in-Ca.patch
  ];

  mesonFlags = old.mesonFlags or [ ] ++ [ (lib.mesonEnable "lua" false) ];
  buildInputs =
    let
      isLua = input: lib.getName input == "luajit";
    in
    assert lib.any isLua old.buildInputs;
    lib.filter (input: !isLua input) old.buildInputs;
})

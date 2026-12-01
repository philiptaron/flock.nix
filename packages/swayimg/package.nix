# swayimg configured by its source, as suckless programs are, rather than by a Lua script run on
# every start: built without Lua, so no init.lua is read, with flock.nix's defaults compiled in.
# Those show the file's information in a Windows 3.1-style status bar along the bottom, in
# Canoe's font, and open a file with its folder around it.
#
# Patches 1, 2, 3 and 5 are for upstream: Lua as a build option, a fix for the window flashing
# what's behind it while it's resized, the status bar, and moving files to the freedesktop Trash
# with GIO. Patches 4 and 6 are ours alone: they change src/defaults.hpp and src/defaults.cpp, the
# configuration, as dwm's config.h would be changed. Delete moves the image to the Trash, which
# `conceal` lists and restores from.
{
  glib,
  lib,
  prev,
}:

prev.swayimg.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of artemsen/swayimg.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-build-Make-Lua-optional.patch
    ./0002-wayland-Don-t-commit-a-blank-buffer-while-resizing.patch
    ./0003-viewer-Add-a-status-bar.patch
    ./0004-defaults-Show-file-information-in-a-status-bar-in-Ca.patch
    ./0005-trash-Move-files-to-the-trash-with-GIO.patch
    ./0006-defaults-Move-the-image-to-the-trash-with-Delete.patch
  ];

  mesonFlags = old.mesonFlags or [ ] ++ [
    (lib.mesonEnable "lua" false)
    (lib.mesonEnable "trash" true)
  ];
  buildInputs =
    let
      isLua = input: lib.getName input == "luajit";
    in
    assert lib.any isLua old.buildInputs;
    lib.filter (input: !isLua input) old.buildInputs ++ [ glib ];
})

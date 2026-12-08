# Ghostty, with three changes:
#
# - GTK draws its windows with Vulkan. Ghostty turns GTK's Vulkan support off before GTK starts,
#   overriding GDK_DISABLE, so GTK falls back to its GL renderer, under which Ghostty's tab bar
#   flickers black on zebul's NVIDIA card. GTK prefers Vulkan where it works;
#   `GSK_RENDERER=gl ghostty` still gets the GL renderer.
# - `shell-integration-features = no-path` keeps Ghostty's directory off the PATH of the command it
#   runs, too, not only out of what the shell integration adds.
# - An `app.new-split` D-Bus action, like `app.new-tab`, splits the surface with a given ID and runs
#   a given command in the new split. ghostty-layout's panes split themselves with it.
{ prev }:

prev.ghostty.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of ghostty-org/ghostty.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [
    ./0001-gtk-let-GTK-use-Vulkan.patch
    ./0001-termio-let-no-path-keep-Ghostty-s-directory-off-PATH.patch
    ./0001-gtk-add-an-app.new-split-action-that-splits-a-given-.patch
  ];
})

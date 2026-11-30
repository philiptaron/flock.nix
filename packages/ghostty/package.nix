# Ghostty, letting GTK draw its windows with Vulkan. Ghostty turns GTK's Vulkan support off before
# GTK starts, overriding GDK_DISABLE, so GTK falls back to its GL renderer, under which Ghostty's
# tab bar flickers black on zebul's NVIDIA card. GTK prefers Vulkan where it works;
# `GSK_RENDERER=gl ghostty` still gets the GL renderer.
{ prev }:

prev.ghostty.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of ghostty-org/ghostty.
  # overlays/default.nix says how to change them.
  patches = old.patches or [ ] ++ [ ./0001-gtk-let-GTK-use-Vulkan.patch ];
})

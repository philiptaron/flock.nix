# Vim, with the automkdir package, which creates a file's missing directories when it's written.
{ prev }:

prev.vim.overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of vim/vim. overlays/default.nix says how to
  # change them.
  patches = old.patches or [ ] ++ [ ./0001-runtime-automkdir-include-the-automkdir-package.patch ];
})

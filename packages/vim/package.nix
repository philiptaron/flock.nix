# Vim, set up the same way on every machine that has it from this flake, with nothing in the home
# directory: the vimrc here is its system vimrc, $VIM/vimrc, and vimfiles/ and the plugins below are
# in $VIM/vimfiles, on its default 'runtimepath' and 'packpath'. ~/.vim comes first on both still,
# for what's only one machine's, and for the spell file `zg` writes to.
#
# It also carries the automkdir package, which creates a file's missing directories when it's
# written; the vimrc loads it.
{
  lib,
  prev,
}:

let
  # The plugins, by nixpkgs' names, from nixpkgs' sources. Only the sources: nixpkgs' plugin
  # packages build their help tags with `vim`, which is this package.
  plugins = lib.genAttrs [
    "vim-abolish"
    "vim-airline"
    "vim-autoformat"
    "vim-better-whitespace"
    "vim-dispatch"
    "vim-endwise"
    "vim-nix"
    "vim-repeat"
    "vim-surround"
    "vim-unimpaired"
  ] (name: prev.vimPlugins.${name}.src);
in
(prev.vim.override { vimrc = ./vimrc; }).overrideAttrs (old: {
  # Patches we carry, from commits in the `h` clone of vim/vim. overlays/default.nix says how to
  # change them.
  patches = old.patches or [ ] ++ [ ./0001-runtime-automkdir-include-the-automkdir-package.patch ];

  postInstall = old.postInstall + ''
    vimfiles=$out/share/vim/vimfiles
    cp -r ${./vimfiles} $vimfiles
    chmod -R u+w $vimfiles
    mkdir -p $vimfiles/pack/plugins/start
    ${lib.concatLines (
      lib.mapAttrsToList (name: src: ''
        cp -r ${src} $vimfiles/pack/plugins/start/${name}
        chmod -R u+w $vimfiles/pack/plugins/start/${name}
        if [ -d $vimfiles/pack/plugins/start/${name}/doc ]; then
          $out/bin/vim -u NONE -i NONE -N -es \
            -c "helptags $vimfiles/pack/plugins/start/${name}/doc" -c quit
        fi
      '') plugins
    )}
  '';
})

{ pkgs, ... }:

let
  dotfiles = pkgs.dotfiles;
in
{
  # Use Vim as the editor of choice.
  programs.vim.enable = true;
  programs.vim.defaultEditor = true;

  # `firefox` is a web browser.
  # http://www.mozilla.com/en-US/firefox/
  programs.firefox.enable = true;
  programs.firefox.package = pkgs.firefox;

  # Leave out the packages' `doc` outputs: HTML manuals and the like, about 200 MiB, which are on
  # the web. Man and info pages stay.
  documentation.doc.enable = false;

  # Turn on polkit (ew)
  security.polkit.enable = true;

  # Turn on sudo explicitly. In time, let's explore having other privilege escalators.
  security.sudo.enable = true;

  # I use `callPackage` as a way to avoid having with statements or prefix everything with `pkgs.`
  environment.systemPackages = pkgs.callPackage ./system-packages.nix { };
  users.users.philip.packages = pkgs.callPackage ./philip-packages.nix { };

  systemd.user.tmpfiles.users.philip.rules = [
    "L+ %h/.config/gdb/gdbinit - - - - ${dotfiles}/gdbinit"
    # Ghostty's config takes in `linux` from beside it with `config-file = ?linux`, and finds the
    # themes it names in `themes`.
    "L+ %h/.config/ghostty/config - - - - ${dotfiles}/ghostty/config"
    "L+ %h/.config/ghostty/linux - - - - ${dotfiles}/ghostty/linux"
    "L+ %h/.config/ghostty/themes - - - - ${dotfiles}/ghostty/themes"
  ];
}

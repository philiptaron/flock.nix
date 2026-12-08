# Dotfiles collection - processed config files for various programs.
{
  h,
  replaceVars,
  runCommand,
  stdenv,
}:

let
  # Process bashrc with variable substitutions.
  bashrc = replaceVars ./bash/bashrc {
    h = h.unwrapped;
  };
in
runCommand "dotfiles" { } ''
  mkdir -p $out

  # Processed files
  cp ${bashrc} $out/bashrc

  # Raw files
  cp ${./curl/curlrc} $out/curlrc
  cp ${./gdb/gdbinit} $out/gdbinit
  mkdir -p $out/ghostty
  cp ${./ghostty/config} $out/ghostty/config
  cp -r ${./ghostty/themes} $out/ghostty/themes
  ${
    if stdenv.hostPlatform.isDarwin then
      "cp ${./ghostty/macos} $out/ghostty/macos"
    else
      "cp ${./ghostty/linux} $out/ghostty/linux"
  }
  cp ${./readline/inputrc} $out/inputrc
  cp ${./ssh/personal_id_ed25519.pub} $out/ssh-public-key
  cp ${./tmux/tmux.conf} $out/tmux.conf
  cp ${./wget/wgetrc} $out/wgetrc
  cp ${./Library/LaunchAgents/add-ssh-keys.plist} $out/add-ssh-keys.plist

''

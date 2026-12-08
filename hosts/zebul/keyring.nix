{
  # oo7 is the Secret Service: libsecret's clients (git's credential helper, `secret-tool`) keep
  # their secrets in it. It reads gnome-keyring's old keyrings in ~/.local/share/keyrings. pam_oo7
  # unlocks it at login, through `login`, which greetd's PAM service stacks.
  services.oo7.enable = true;

  # The SSH agent: gcr's, a systemd user service that doesn't need GNOME.
  services.gnome.gcr-ssh-agent.enable = true;
}

{
  users.users.philip = {
    isNormalUser = true;
    description = "Philip Taron";
    extraGroups = [ "wheel" ];

    openssh.authorizedKeys.keys = [
      # A resident FIDO2 key on the YubiKey: logging in takes the key and a touch.
      "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBK9E1JDGl8cdwpCWwQYBSiBPQ+laR8YPbTSWLuONuRHY4xkU+4Eo/rc+kyzjbWF+26lCOsZHqhymoLRd3mQ3INsAAAAEc3NoOg== ssh:"

      # My personal key, the one GitHub has (https://github.com/philiptaron.keys).
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZ5/4RqdGLF7RdIpSexX21ORz/RX0GW3iS/frd7FEyg philip.taron@gmail.com"
    ];
  };

  # sudo takes philip's password, set after install with
  # `nixos-enter --root /mnt -c 'passwd philip'`; `nixos-install` sets root's.
}

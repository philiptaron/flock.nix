{
  users.users.philip = {
    isNormalUser = true;
    description = "Philip Taron";
    extraGroups = [ "wheel" ];

    openssh.authorizedKeys.keys = [
      # Resident FIDO2 keys on the YubiKeys: logging in takes a key and a touch.
      "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBK9E1JDGl8cdwpCWwQYBSiBPQ+laR8YPbTSWLuONuRHY4xkU+4Eo/rc+kyzjbWF+26lCOsZHqhymoLRd3mQ3INsAAAAEc3NoOg== ssh:"
      "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBLUjezB4q0GlR7d5TU1WVg6lv+4esUgip6soGotUYsx1yuv+46QUYDjRJiA+0n3TXWZGQp3P6O529LH0JkqcUvMAAAAEc3NoOg== ssh:"

      # My personal key, the one GitHub has (https://github.com/philiptaron.keys).
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKZ5/4RqdGLF7RdIpSexX21ORz/RX0GW3iS/frd7FEyg philip.taron@gmail.com"
    ];
  };

  # sudo takes philip's password, set after install with
  # `nixos-enter --root /mnt -c 'passwd philip'`; `nixos-install` sets root's.
}

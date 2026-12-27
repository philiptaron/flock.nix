{
  # The IDs of the users and groups that NixOS doesn't number itself, as first given out here. With
  # them pinned, userborn makes the same /etc/passwd and /etc/group from nothing, so neither is state
  # to keep.
  users.users.nscd.uid = 999;
  users.users.sshd.uid = 998;
  users.users.systemd-oom.uid = 997;
  users.groups.nscd.gid = 999;
  users.groups.sshd.gid = 998;
  users.groups.systemd-coredump.gid = 997;
  users.groups.systemd-oom.gid = 996;

  users.users.philip = {
    isNormalUser = true;
    uid = 1000;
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

  # The passwords' hashes, philip's for sudo and root's for the console, are in root-only files,
  # since this repo is public. install.sh says how to make them. Userborn copies them to /etc/shadow
  # each time it runs, and without mutable users, `passwd` can't change them. To change one:
  #   h=$(mkpasswd) && echo "$h" | ssh root@mimas 'cat > /var/lib/secrets/philip.crypt; systemctl restart userborn'
  users.mutableUsers = false;
  users.users.philip.hashedPasswordFile = "/var/lib/secrets/philip.crypt";
  users.users.root.hashedPasswordFile = "/var/lib/secrets/root.crypt";
}

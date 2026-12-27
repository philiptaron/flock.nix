# How every host is set up at boot: its /etc, its users and groups, and the rest of what NixOS's
# activation scripts did.
{
  # Mount /etc in the initrd as an overlay, in place of the Perl script that filled it in with
  # symlinks at each boot, which took 0.1 s. Under the overlay is an image of the /etc that NixOS
  # makes; what's written at run time goes in /.rw-etc/upper, on the root filesystem. The one file there
  # that has to be kept is machine-id: the journal and the DHCP client's identity go by it.
  system.etc.overlay.enable = true;

  # Have nixos-init, a small Rust program, do the rest of what the activation scripts did in the
  # initrd: /run/current-system, /bin/sh, /usr/bin/env, and the kernel's modprobe and firmware
  # paths. It runs no activation scripts at boot, so nothing here can use system.activationScripts
  # or boot.postBootCommands; use a systemd service.
  system.nixos-init.enable = true;

  # Users and groups from userborn, in place of NixOS's Perl activation script. nixos-init needs it.
  #
  # Userborn never reuses a UID or GID and never changes one that's already given out. A user dropped
  # from the config is disabled, not deleted. It only replaces a password's hash when the config gives
  # one; each host's users.nix says where its hashes are.
  # https://github.com/nikstur/userborn
  services.userborn.enable = true;
}

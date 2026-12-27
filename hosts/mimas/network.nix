{
  # Networking through systemd-networkd, not the scripted NixOS networking.
  networking.useNetworkd = true;
  systemd.network.enable = true;
  networking.useDHCP = false;

  # DHCP on any Ethernet port: the onboard I226-V, or a USB adapter.
  systemd.network.networks."ether-uses-dhcp" = {
    matchConfig.Type = "ether";
    matchConfig.Name = "e*";
    networkConfig.DHCP = "yes";
    dhcpV4Config.UseMTU = true;
  };

  # Wi-Fi (the AX211). iwd associates and networkd does DHCP. The passphrase goes in
  # /var/lib/iwd/<SSID>.psk, outside the Nix store; `iwctl station wlan0 connect <SSID>` writes it.
  networking.wireless.iwd.enable = true;
  systemd.network.networks."wlan-uses-dhcp" = {
    matchConfig.Type = "wlan";
    networkConfig.DHCP = "yes";
  };

  # Online is any one link up, wired or Wi-Fi. Waiting for every link held boot for wait-online's
  # full two minutes whenever an Ethernet port (the onboard one, or the hub's) had no cable.
  systemd.network.wait-online.anyInterface = true;

  # Tailscale waits for that, and has to: when it starts before there's a network, it can take over DNS and
  # not get it working again (https://github.com/NixOS/nixpkgs/issues/527403). It only needs IPv4. But
  # networkd isn't done with a link before the link has its own IPv6 address, and the kernel holds that back
  # for up to 1 s at random, and 1 s more to ask if another machine has it. The address is made from the
  # MAC address, so none does: don't ask.
  systemd.network.wait-online.extraArgs = [ "--ipv4" ];
  boot.kernel.sysctl."net.ipv6.conf.enp86s0.accept_dad" = 0;
  boot.kernel.sysctl."net.ipv6.conf.wlan0.accept_dad" = 0;

  # Join the tailnet (`tailscale up` once, after the first boot).
  services.tailscale.enable = true;

  # Tailscale SSH, which colmena deploys over as root (deployment.nix). The tailnet policy lets my
  # own devices in as root, and tailscaled answers on the tailnet address before sshd sees it, so
  # sshd's `PermitRootLogin = "no"` below still holds everywhere else.
  services.tailscale.extraSetFlags = [ "--ssh" ];

  # SSH with keys only (users.nix), so the box can be reached before it's on the tailnet.
  #
  # sshd's host keys are state, so they're in /var. Tailscale SSH uses any that it finds in /etc/ssh
  # before its own in /var/lib/tailscale/ssh, so keep them out of there.
  services.openssh = {
    enable = true;
    hostKeys = [
      {
        type = "rsa";
        bits = 4096;
        path = "/var/lib/ssh/ssh_host_rsa_key";
      }
      {
        type = "ed25519";
        path = "/var/lib/ssh/ssh_host_ed25519_key";
      }
      {
        type = "mldsa44-ed25519";
        path = "/var/lib/ssh/ssh_host_mldsa44_ed25519_key";
      }
      {
        type = "ecdsa";
        bits = 384;
        path = "/var/lib/ssh/ssh_host_ecdsa_nistp384_key";
      }
    ];
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  networking.firewall.enable = true;
  networking.nftables.enable = true;
}

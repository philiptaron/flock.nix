{ pkgs, ... }:

{
  # `wireshark` is a network packet tracing application
  # https://www.wireshark.org/
  programs.wireshark.enable = true;

  # Use Tailscale.
  services.tailscale.enable = true;

  # Serve as a Tailscale peer relay for tailnet devices that can't connect directly
  # (e.g. behind CGNAT abroad), so they relay through zebul instead of DERP.
  # zebul sits directly on the cable modem with a public IPv4, so no port forward is needed.
  # Which devices may use the relay is controlled by a `tailscale.com/cap/relay` grant in the tailnet policy.
  # https://tailscale.com/docs/features/peer-relay
  services.tailscale.extraSetFlags = [ "--relay-server-port=40000" ];
  networking.firewall.allowedUDPPorts = [ 40000 ];

  # Enable networking through systemd-networkd; don't use the built-in NixOS modules.
  networking.useNetworkd = true;
  systemd.network.enable = true;

  # Adjust wlan0 to have the highest MTU that this device offers.
  # Match on the driver rather than the kernel-assigned name, which udev warns
  # is "potentially unpredictable".
  systemd.network.links = {
    "79-wlan0" = {
      matchConfig.Driver = "mt7921e";
      matchConfig.Type = "wlan";
      linkConfig.NamePolicy = "keep kernel";
      linkConfig.MTUBytes = "2304";
    };
  };

  # Use DHCP to configure Ethernet devices.
  systemd.network.networks."ether-uses-dhcp" = {
    matchConfig.Type = "ether";
    matchConfig.Name = "e*";
    networkConfig.DHCP = "yes";
    dhcpV4Config.UseMTU = true;
  };

  # The modem takes 4 s to negotiate the 2.5 Gb/s link after zebul brings it up, and stage 2's
  # networkd didn't bring it up until 5.5 s into boot, so carrier came at 9.5 s and the address at
  # 13 s. Load r8169 in the initrd (boot.nix) and have the initrd's networkd bring Ethernet links
  # up, and do nothing else with them, so the negotiation runs during the rest of boot. The initrd
  # doesn't flush interfaces before switching root, and networkd leaves links up when it stops, so
  # stage 2's networkd finds the link up and starts DHCP when carrier comes.
  boot.initrd.systemd.network.enable = true;
  boot.initrd.systemd.network.networks."ether-link-up" = {
    matchConfig.Type = "ether";
    matchConfig.Name = "e*";
    networkConfig.DHCP = "no";
    networkConfig.IPv6AcceptRA = false;
  };

  # Join the house Wi-Fi (the Linksys) only to reach devices on its LAN; internet stays on the
  # wired modem link, because the Linksys corrupts traffic leaving its wired ports.
  # iwd associates; networkd does DHCP. The passphrase lives in /var/lib/iwd/Taron.psk,
  # outside the Nix store.
  networking.wireless.iwd.enable = true;
  systemd.network.networks."wlan-house-lan" = {
    matchConfig.Type = "wlan";
    networkConfig.DHCP = "ipv4";
    networkConfig.IPv6AcceptRA = false;
    dhcpV4Config = {
      UseGateway = false;
      UseDNS = false;
      UseDomains = false;
      UseHostname = false;
    };
    linkConfig.RequiredForOnline = "no";
  };

  # Don't use DHCP in general, though, especially not with scripted networking.
  networking.useDHCP = false;

  networking.firewall.enable = true;
  networking.nftables.enable = true;

  # zebul sits on a public IPv4 directly on the cable modem. Drop forwarded traffic so zebul never
  # routes between networks (e.g. from its ISP segment into the house LAN), whatever turns on IP
  # forwarding.
  networking.firewall.filterForward = true;
}

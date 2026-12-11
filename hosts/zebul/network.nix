{ lib, pkgs, ... }:

let
  # The links whose DHCP address is saved on the way down and asked for again on the way up
  # (below), and the .network that configures each.
  dhcpRememberedLinks = {
    enp14s0 = "ether-uses-dhcp";
    wlan0 = "wlan-house-lan";
  };
in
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

  # Use DHCP on the onboard Ethernet port, which is cabled to the modem. Only that port: boot
  # waits for every link a .network matches to come up, so a second port with no cable in it would
  # hold back network-online.target, and Tailscale with it, for 2 minutes.
  systemd.network.networks."ether-uses-dhcp" = {
    matchConfig.Name = "enp14s0";
    networkConfig.DHCP = "yes";
    # Skip IPv6 duplicate address detection. networkd doesn't count the link as configured until
    # its link-local address passes it, which took until 1.3 s after carrier, 0.4 s after the DHCP
    # address. The link's other end is the modem, and the addresses come from zebul's own MAC.
    networkConfig.IPv6DuplicateAddressDetection = 0;
    dhcpV4Config.UseMTU = true;
    # Keep the lease when networkd stops, so the ISP still has it at the next boot (below).
    dhcpV4Config.SendRelease = false;
  };

  # Ask for the addresses zebul had when it went down. For 0.2 to 0.8 s after carrier, nothing
  # answers a DHCP packet on the wired link, so networkd's first DISCOVER, sent at carrier, is
  # always lost, and its retry comes 3 to 5 s later; Wi-Fi's first DISCOVER is lost the same way.
  # Asking for a known address (INIT-REBOOT) retries after 1 s, so the wired address came 0.9 to
  # 1.0 s after carrier rather than 3.7 s. networkd doesn't keep leases across reboots, so save the
  # addresses on the way down and give them to networkd as RequestAddress= on the way up, in
  # drop-ins under /run: the wired one is zebul's public address, so it stays out of this repo. If
  # a server has moved zebul, it refuses the address and networkd starts over with a DISCOVER.
  systemd.services.dhcp-last-address-restore = {
    description = "Ask DHCP for the addresses zebul had when it went down";
    wantedBy = [ "systemd-networkd.service" ];
    before = [ "systemd-networkd.service" ];
    # networkd starts before sysinit.target, so this has to as well.
    unitConfig.DefaultDependencies = false;
    unitConfig.RequiresMountsFor = "/var/lib/dhcp-last-address";
    serviceConfig.Type = "oneshot";
    script = lib.concatStrings (
      lib.mapAttrsToList (link: network: ''
        address=$(cat /var/lib/dhcp-last-address/${link} 2>/dev/null) || address=
        case $address in
          *[!0-9.]* | "") ;;
          *)
            mkdir -p /run/systemd/network/${network}.network.d
            printf '[DHCPv4]\nRequestAddress=%s\n' "$address" \
              > /run/systemd/network/${network}.network.d/request-address.conf
            ;;
        esac
      '') dhcpRememberedLinks
    );
  };

  # Ordered after networkd and iwd so that it stops, and saves the addresses, while they still
  # hold them: when iwd disconnects, networkd drops Wi-Fi's address.
  systemd.services.dhcp-last-address-save = {
    description = "Save the DHCP addresses for the next boot";
    wantedBy = [ "multi-user.target" ];
    after = [
      "systemd-networkd.service"
      "iwd.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "dhcp-last-address";
      ExecStart = "${pkgs.coreutils}/bin/true";
      ExecStop = pkgs.writeShellScript "dhcp-last-address-save" ''
        for link in ${lib.concatStringsSep " " (lib.attrNames dhcpRememberedLinks)}; do
          address=$(${pkgs.iproute2}/bin/ip -4 -o addr show dev "$link" dynamic scope global \
            | ${pkgs.gawk}/bin/awk '{ split($4, a, "/"); print a[1]; exit }')
          [ -n "$address" ] || continue
          echo "$address" > "$STATE_DIRECTORY/$link.new"
          mv "$STATE_DIRECTORY/$link.new" "$STATE_DIRECTORY/$link"
        done
      '';
    };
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

  # Give up on a WPA handshake after 2 s, not 5, should the first association fail (see
  # disable_clc below); iwd's retry, which works, waits for this timeout. A working handshake here
  # finishes within 50 ms.
  networking.wireless.iwd.settings.EAPoL.MaxHandshakeTime = 2;

  # Start in the US regulatory domain rather than the world one, which allows only passive scans
  # on 5 GHz until a beacon has been heard on the channel. iwd's first scan at boot, of the
  # channels it has seen the house network on, listens about 60 ms per channel, less than the
  # 100 ms between beacons, so it missed the access point on channel 40, and the full scan that
  # followed took 3.8 s: Wi-Fi connected 4.6 s after iwd brought the interface up.
  #
  # Don't send the firmware its per-country channel and power tables (CLC). Once it has the US ones,
  # the first association after it loads fails: the access point's responses go unacknowledged and
  # it never starts the WPA handshake (8 of 9 driver reloads; 6 of 6 worked without the tables, as
  # did 9 of 10 boots in the world domain, where the US tables arrive only after associating). The
  # tables would only add 6 GHz and UNII-4 channels, which the house network doesn't use.
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom=US
    options mt7921_common disable_clc=1
  '';
  systemd.network.networks."wlan-house-lan" = {
    matchConfig.Type = "wlan";
    networkConfig.DHCP = "ipv4";
    networkConfig.IPv6AcceptRA = false;
    dhcpV4Config = {
      # Keep the lease when networkd stops, so the Linksys still has it at the next boot (above).
      SendRelease = false;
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

# The systemd that runs the machine, built against its kernel's types (nixpkgs' `linuxPackages.systemd`).
#
# The patches send the DHCPv4 client's first DHCPDISCOVER again after 0.4, 0.8, 1.2 and 2.0 s, not only
# after 3 to 5 s: the first one is lost when what's behind the link, such as a cable modem, isn't ready yet. They
# are commits in the clone of systemd/systemd; overlays/default.nix says how to change them.
{ prev }:

prev.systemd.overrideAttrs (old: {
  patches = old.patches ++ [
    ./0001-sd-dhcp-client-resend-the-first-DHCPDISCOVER-sooner.patch
    ./0002-test-dhcp-client-test-quick-retries-of-DHCPDISCOVER.patch
    ./0003-man-document-quick-retries-of-DHCPDISCOVER.patch
  ];
})

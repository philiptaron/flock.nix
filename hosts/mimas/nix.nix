{
  # Build on zebul (a 7950X, 32 jobs) wherever possible. Nix sends each build to zebul first, and
  # builds here only what must stay local, or when all of zebul's slots are busy.
  #
  # This goes over Tailscale SSH as root, so the tailnet policy has to let mimas's root SSH to
  # zebul's root.
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      hostName = "zebul.tail0e0e4.ts.net";
      protocol = "ssh-ng";
      system = "x86_64-linux";
      sshUser = "root";
      maxJobs = 32;
      speedFactor = 10;
      supportedFeatures = [
        "benchmark"
        "big-parallel"
        "kvm"
        "nixos-test"
      ];
      # Tailscale SSH's host key, SHA256:fAJtSwlyLA2DCfItlBB/aHHn2+MpwXufTIDj20hZlb8.
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUoza2dsMGcxZXJpeW1lVUxPSCsyYjBlWmtwZmpjSm1CdHUvajlTU3NIaTk=";
    }
  ];

  # Let zebul fetch from the binary cache itself instead of having mimas upload everything.
  nix.settings.builders-use-substitutes = true;

  # Let me copy closures here (`nixos-rebuild --target-host`) without a signing key.
  nix.settings.trusted-users = [ "philip" ];
}

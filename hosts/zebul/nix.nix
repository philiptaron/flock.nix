{ ... }:

{
  # Let's try having a small set of build machines.
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      # Mac mini (Mac18,5, 12 cores). Over its own sshd as root, whose authorized_keys has this key.
      hostName = "luna.tail0e0e4.ts.net";
      protocol = "ssh-ng";
      system = "aarch64-darwin";
      sshUser = "root";
      sshKey = "/home/philip/.ssh/personal_id_ed25519";
      maxJobs = 12;
      # It's the only Mac here, so what needs this feature has nowhere else to build.
      supportedFeatures = [ "big-parallel" ];
      # SHA256:s6zaphCWVFQyar/2uOcnSTE5LRUNGJqcdNWu9+6FKCI.
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUJFMmlJZHJMM3AzY2pSTWtvaXdSOW1UdzYxUkpkUUt5RzZValhTeTdlVTYK";
    }
    {
      # Shared work box (80-core Ampere, NixOS); keep our share of it modest.
      hostName = "smarm1.eng.qumulo.com";
      protocol = "ssh-ng";
      system = "aarch64-linux";
      sshUser = "philip";
      sshKey = "/home/philip/.ssh/qumulo_id_ed25519";
      maxJobs = 8;
      speedFactor = 2;
      supportedFeatures = [
        "benchmark"
        "big-parallel"
        "kvm"
        "nixos-test"
        "gccarch-armv8-a"
      ];
      # SHA256:NI1Cz8gOaxlClfV/bLZdAPwXxvd4taH6nRh2cynNJUw.
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUp0R0l1cmlqMHhseVRSQmNadHdoU0o1WldxSGtwUWRlNnZQcVZUTnlhbkE=";
    }
  ];

  # Allow the Nix daemon's environment to be configured from a normal (root-owned) file.
  systemd.services.nix-daemon.serviceConfig.EnvironmentFile = "/etc/nixos/nix-daemon-environment";
}

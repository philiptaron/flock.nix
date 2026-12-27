{ lib, ... }:

{
  # The IDs of the users and groups that NixOS doesn't number itself, as first given out here. They
  # own files: the TPM's keystore (tss), the greeter's state (greeter) and my home. With them pinned,
  # userborn makes the same /etc/passwd and /etc/group from nothing, so neither is state to keep.
  users.users = lib.mkMerge [
    (lib.mapAttrs (_: uid: { inherit uid; }) {
      greeter = 999;
      nscd = 995;
      pcscd = 985;
      philip = 1000;
      rtkit = 994;
      systemd-oom = 993;
      tss = 986;
    })
    {
      philip = {
        isNormalUser = true;
        description = "Philip Taron";
        extraGroups = [
          "podman"
          "tss"
          "wheel"
          "wireshark"
        ];
      };
    }
  ];
  users.groups = lib.mapAttrs (_: gid: { inherit gid; }) {
    greeter = 999;
    nscd = 996;
    pcscd = 980;
    polkituser = 995;
    rtkit = 994;
    systemd-coredump = 993;
    systemd-oom = 992;
    tss = 988;
    wireshark = 987;
  };
}

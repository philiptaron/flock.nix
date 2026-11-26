{ pkgs, ... }:

{
  programs.virt-manager.enable = true;
  virtualisation.libvirtd.enable = true;

  # QEMU for the guests run here: KVM-accelerated x86_64, and emulated AArch64 and RISC-V. All of
  # QEMU's targets are about 1 GiB; these three, about a third of that. Overriding the top-level
  # `qemu` instead would carry these targets into the QEMU that NixOS tests run their VMs in,
  # which nixpkgs builds with `qemu.override`.
  virtualisation.libvirtd.qemu.package = pkgs.qemu.override {
    hostCpuTargets = [
      "x86_64-softmmu"
      "aarch64-softmmu"
      "riscv64-softmmu"
    ];
  };

  # The overlay's libvirt has no Cloud Hypervisor driver, so no virtchd to put cloud-hypervisor on
  # the path of.
  systemd.services.virtchd.enable = false;
}

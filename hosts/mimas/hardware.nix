# An Intel NUC 13 Pro (NUC13VYKi5): Core i5-1340P (Raptor Lake-P), 2x 16 GB DDR4-3200, Iris Xe,
# Intel I226-V 2.5 GbE, Intel AX211 Wi-Fi and Bluetooth, Thunderbolt 4.
{
  # The AX211 (iwlwifi), Iris Xe (i915 GuC/HuC) and Bluetooth (ibt) all want firmware. This takes
  # all of linux-firmware; zebul's hardware.nix shows how to trim it to the files the devices load.
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  # The drivers are built into the kernel (./kernel), and start before the root filesystem is mounted: put
  # their firmware in the initrd.
  boot.initrd.extraFirmwarePaths = [
    "i915/adlp_dmc.bin"
    "i915/adlp_guc_70.bin"
    "i915/tgl_huc.bin"
    "intel/ibt-0040-0041.ddc"
    "intel/ibt-0040-0041.sfi"
    "iwlwifi-so-a0-gf-a0-89.ucode"
    "iwlwifi-so-a0-gf-a0.pnvm"
    "regulatory.db"
    "regulatory.db.p7s"
  ];
}

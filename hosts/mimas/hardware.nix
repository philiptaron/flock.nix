# An Intel NUC 13 Pro (NUC13VYKi5): Core i5-1340P (Raptor Lake-P), 2x 16 GB DDR4-3200, Iris Xe,
# Intel I226-V 2.5 GbE, Intel AX211 Wi-Fi and Bluetooth, Thunderbolt 4.
{
  # The AX211 (iwlwifi), Iris Xe (i915 GuC/HuC) and Bluetooth (ibt) all want firmware. This takes
  # all of linux-firmware; zebul's hardware.nix shows how to trim it to the files the devices load.
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  # From `nixos-generate-config --show-hardware-config` on the installer.
  boot.initrd.availableKernelModules = [
    "nvme"
    "sd_mod"
    "thunderbolt"
    "usb_storage"
    "usbhid"
    "xhci_pci"
  ];
  boot.kernelModules = [ "kvm-intel" ];
}

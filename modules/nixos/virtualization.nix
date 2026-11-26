{
  programs.virt-manager.enable = true;
  virtualisation.libvirtd.enable = true;

  # The overlay's libvirt has no Cloud Hypervisor driver, so no virtchd to put cloud-hypervisor on
  # the path of.
  systemd.services.virtchd.enable = false;
}

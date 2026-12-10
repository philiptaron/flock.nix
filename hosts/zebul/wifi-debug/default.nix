# For one boot: watch the Wi-Fi card's first association from the moment it registers. The first
# WPA handshake after the mt7921 firmware loads gets no EAPOL frames at all (every boot, and every
# driver reload), and iwd retries after its timeout. This shows where the frames go: the firmware's
# own log, every frame the card hands the driver, why the driver or mac80211 drops one, mac80211's
# association messages and driver calls, and iwd's netlink traffic. Output goes to
# /var/tmp/bootreport/wifi-boot/<boot id>/ and the kernel trace buffer; remove this module after.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  out = "/var/tmp/bootreport/wifi-boot";
  tracing = "/sys/kernel/tracing";
  fwDebug = "/sys/kernel/debug/ieee80211/phy0/mt76/fw_debug";

  # Offsets in struct sk_buff (7.3.8, from BTF): len at 112, data at 208. On x86-64 the third
  # argument, the skb in both functions, is in %dx.
  capture = pkgs.writeShellScript "wifi-debug-capture" ''
    set -u
    dir=${out}/$(cat /proc/sys/kernel/random/boot_id)
    mkdir -p "$dir"

    # mt7921 creates its debugfs files just after the card registers.
    for _ in $(seq 200); do [ -e ${fwDebug} ] && break; sleep 0.01; done
    echo 1 > ${fwDebug}

    echo 'p:wifi/queue_rx mt7921_queue_rx_skb q=%si:u32 len=+112(%dx):u32 rxd=+0(+208(%dx)):x32[6]' \
      >> ${tracing}/kprobe_events
    echo 'p:wifi/mt76_rx mt76_rx q=%si:u32 len=+112(%dx):u32' >> ${tracing}/kprobe_events
    echo 1 > ${tracing}/events/wifi/enable
    echo 1 > ${tracing}/events/skb/kfree_skb/enable

    end=$((SECONDS + 30))
    while [ "$SECONDS" -lt "$end" ]; do
      echo "== $(cut -d ' ' -f 1 /proc/uptime)"
      ${pkgs.iw}/bin/iw dev wlan0 station dump 2>&1
      sleep 0.1
    done > "$dir/stations.txt"

    echo 0 > ${tracing}/events/skb/kfree_skb/enable
    echo 0 > ${tracing}/events/wifi/enable
    echo 0 > ${fwDebug}
  '';
in
{
  boot.kernelPatches = [
    {
      name = "wifi: mt76: mt7921: log why mt7921_mac_fill_rx() drops a frame";
      patch = ./0001-wifi-mt76-mt7921-log-why-mt7921_mac_fill_rx-drops-a-.patch;
      # mac80211's association and station debug messages, as mac80211_msg trace events; its RX
      # handlers out of line, so each can be probed; and its per-handler RX counters in debugfs.
      structuredExtraConfig = with lib.kernel; {
        MAC80211_DEBUG_MENU = yes;
        MAC80211_NOINLINE = yes;
        MAC80211_MLME_DEBUG = yes;
        MAC80211_STA_DEBUG = yes;
        MAC80211_MESSAGE_TRACING = yes;
        MAC80211_DEBUG_COUNTERS = yes;
      };
    }
  ];

  boot.kernelParams = [
    # Each enabled as its module loads.
    "trace_event=mac80211:*:mod:mac80211,mac80211_msg:*:mod:mac80211,cfg80211:*:mod:cfg80211,mt76:dev_irq:mod:mt76"
    # The patch's messages.
    "mt7921_common.dyndbg=+p"
  ];

  # Started when the card registers (phy0 appears), about 1.1 s after iwd starts and 0.5 s before
  # iwd brings the interface up.
  services.udev.extraRules = ''
    SUBSYSTEM=="ieee80211", ACTION=="add", KERNEL=="phy0", TAG+="systemd", ENV{SYSTEMD_WANTS}+="wifi-debug-capture.service"
  '';
  systemd.services.wifi-debug-capture = {
    description = "Capture the Wi-Fi card's first association";
    unitConfig.DefaultDependencies = false;
    unitConfig.RequiresMountsFor = [ out ];
    serviceConfig.ExecStart = capture;
  };

  # iwd's netlink traffic, from before iwd starts.
  systemd.services.wifi-debug-iwmon = {
    description = "Record iwd's netlink traffic";
    wantedBy = [ "iwd.service" ];
    before = [ "iwd.service" ];
    unitConfig.DefaultDependencies = false;
    unitConfig.RequiresMountsFor = [ out ];
    serviceConfig = {
      ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p ${out}";
      ExecStart = "${pkgs.coreutils}/bin/timeout --signal=INT 90 ${config.networking.wireless.iwd.package}/bin/iwmon -w ${out}/iwmon-%b.pcap";
      SuccessExitStatus = [ 124 ];
      StandardOutput = "null";
    };
  };
}

# WirePlumber, with the camera monitors no longer holding its event dispatcher while a camera node
# activates. Activating the C920's node waits on PipeWire enumerating its formats, ~1.7 s, and
# every other event queues behind it, such as an ALSA card's device-added and select-profile: one
# login set the S/PDIF output's profile only once the camera was done. From the
# camera-create-node-async-0.5.20 branch of the wireplumber h clone; camera-create-node-async has
# it on master, for upstream.
{ prev }:

prev.wireplumber.overrideAttrs (old: {
  patches = old.patches or [ ] ++ [
    ./0001-monitors-v4l2-libcamera-don-t-block-the-dispatcher-o.patch
  ];
})

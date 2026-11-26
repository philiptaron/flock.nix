# zbar without its video support: zbarcam and the Qt and GTK widgets that show a camera feed. What
# uses zbar here is gst-plugins-bad's zbar element, by way of authenticator's QR code scanning,
# and it needs only libzbar. Video support is what brings Qt 5 into the system.
{ prev }:

prev.zbar.override { enableVideo = false; }

{ lib, pkgs, ... }:

{
  # swayimg (packages/swayimg) shows images, with their file's information in a status bar. It
  # opens what xdg-open is given, such as a screenshot from wayshot's notification (wayshot.nix).
  users.users.philip.packages = [ pkgs.swayimg ];

  # It's the default for raster images. Vector images stay with the browser. These are defaults
  # for every user, in /etc/xdg/mimeapps.list, which ~/.config/mimeapps.list overrides.
  xdg.mime.defaultApplications = lib.genAttrs [
    "image/avif"
    "image/bmp"
    "image/gif"
    "image/heif"
    "image/jpeg"
    "image/jxl"
    "image/png"
    "image/tiff"
    "image/webp"
    "image/x-exr"
    "image/x-portable-anymap"
    "image/x-tga"
  ] (_: "swayimg.desktop");
}

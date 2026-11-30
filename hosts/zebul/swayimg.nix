{ lib, pkgs, ... }:

{
  # swayimg (packages/swayimg) shows images, with their file's information in a status bar. It
  # opens what xdg-open is given, such as a screenshot from wayshot's notification (wayshot.nix).
  users.users.philip.packages = [ pkgs.swayimg ];

  # It's the default for raster images. Vector images stay with the browser. These are defaults
  # for every user, in /etc/xdg/mimeapps.list, which ~/.config/mimeapps.list overrides.
  # `.pbm`, `.pgm` and `.ppm` files each have their own type, not x-portable-anymap's.
  xdg.mime.defaultApplications = lib.genAttrs [
    "image/apng"
    "image/avif"
    "image/bmp"
    "image/gif"
    "image/heif"
    "image/jp2"
    "image/jpeg"
    "image/jpm"
    "image/jpx"
    "image/jxl"
    "image/png"
    "image/qoi"
    "image/tiff"
    "image/webp"
    "image/x-exr"
    "image/x-farbfeld"
    "image/x-portable-anymap"
    "image/x-portable-bitmap"
    "image/x-portable-graymap"
    "image/x-portable-pixmap"
    "image/x-tga"
    "image/x-xbitmap"
  ] (_: "swayimg.desktop");
}

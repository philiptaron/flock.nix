{ lib, pkgs, ... }:

{
  # swayimg (packages/swayimg) shows images, with their file's information in a status bar. It
  # opens what xdg-open is given, such as a screenshot from wayshot's notification (wayshot.nix).
  users.users.philip.packages = [ pkgs.swayimg ];

  # It's the default for images: raster ones, SVG, and cameras' RAW photos. These are defaults for
  # every user, in /etc/xdg/mimeapps.list, which ~/.config/mimeapps.list overrides. `.pbm`,
  # `.pgm` and `.ppm` files each have their own type, not x-portable-anymap's.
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
    "image/svg+xml"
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

    # RAW photos, by camera maker, and dcraw's catch-all for the rest.
    "image/x-adobe-dng"
    "image/x-canon-cr2"
    "image/x-canon-cr3"
    "image/x-dcraw"
    "image/x-fuji-raf"
    "image/x-nikon-nef"
    "image/x-olympus-orf"
    "image/x-panasonic-rw2"
    "image/x-pentax-pef"
    "image/x-sony-arw"
  ] (_: "swayimg.desktop");
}

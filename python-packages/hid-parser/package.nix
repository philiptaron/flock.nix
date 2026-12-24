# Solaar's parser of HID report descriptors. It asks to be built with flit_core before 4, which
# nixpkgs no longer has, but builds with 4 as well.
{ prev }:

prev.hid-parser.overridePythonAttrs (old: {
  postPatch = old.postPatch or "" + ''
    substituteInPlace pyproject.toml --replace-fail 'flit_core >=3.2,<4' 'flit_core >=3.2'
  '';
})

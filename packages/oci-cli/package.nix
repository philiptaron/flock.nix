# oci-cli asks for python-dateutil before 3, and nixpkgs has 4. It only parses dates with it, which
# didn't change.
{ prev }:

prev.oci-cli.overridePythonAttrs (old: {
  pythonRelaxDeps = old.pythonRelaxDeps ++ [ "python-dateutil" ];
})

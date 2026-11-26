{
  gh,
  nixpkgs-review,
  python3,
  writeShellApplication,
}:

let
  python = python3.withPackages (ps: [ (ps.toPythonModule nixpkgs-review) ]);
in

writeShellApplication {
  name = "nixpkgs-review-gha";
  runtimeInputs = [ gh ];
  text = ''
    exec ${python}/bin/python ${./nixpkgs-review-gha.py} "$@"
  '';
}

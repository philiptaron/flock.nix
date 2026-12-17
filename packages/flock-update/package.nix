# `flock-update` updates flake.lock and says what that changes on each host; `flock-update apply`
# also switches them all to it. See main.go.
{
  buildGoModule,
  colmena,
  git,
  lib,
  makeWrapper,
  nvd,
  openssh,
  rom,
}:

buildGoModule {
  pname = "flock-update";
  version = "0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      (lib.fileset.fileFilter (file: file.hasExt "go") ./.)
    ];
  };

  vendorHash = null;

  env.CGO_ENABLED = 0;
  ldflags = [
    "-s"
    "-w"
  ];

  nativeBuildInputs = [ makeWrapper ];

  # Nix and h come from the PATH: the machine's own, with its settings, and h with its identity's
  # store.
  postFixup = ''
    wrapProgram $out/bin/flock-update --prefix PATH : ${
      lib.makeBinPath [
        colmena
        git
        nvd
        openssh
        rom
      ]
    }
  '';

  meta = {
    description = "Update flake.lock, diff each host's system, and switch them to it with apply";
    mainProgram = "flock-update";
    platforms = lib.platforms.linux;
  };
}

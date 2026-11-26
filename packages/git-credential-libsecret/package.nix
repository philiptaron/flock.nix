# Git's libsecret credential helper, which keeps credentials in the Secret Service, built on its
# own from git's source. nixpkgs builds it into git with `git.override { withLibsecret = true; }`,
# but that's a second git next to the plain one nixpkgs-review, nix-prefetch-git and the like
# take; and the overlay can't make that git everyone's `git`, as `git` is used below libsecret.
{
  git,
  glib,
  libsecret,
  pkg-config,
  stdenv,
}:

stdenv.mkDerivation {
  pname = "git-credential-libsecret";
  inherit (git) version src;

  sourceRoot = "git-${git.version}/contrib/credential/libsecret";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    glib
    libsecret
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 git-credential-libsecret -t $out/bin
    runHook postInstall
  '';

  meta = git.meta // {
    description = "Git credential helper that keeps credentials in the Secret Service";
    mainProgram = "git-credential-libsecret";
  };
}

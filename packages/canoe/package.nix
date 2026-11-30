# Canoe, a stacking Wayland compositor with Win 3.x looks. It's not in nixpkgs; this follows the
# package.nix in Canoe's own repository.
#
# This builds philiptaron/canoe, a fork whose main branch is the commits we carry on top of
# roblillack/canoe's main, rebased onto it about weekly. `h go philiptaron/canoe` is its clone
# (`upstream` is roblillack's). To change Canoe, commit on the fork's main and push; to move to
# upstream's latest, `git rebase upstream/main` there and force-push. Then point `rev` here at the
# fork's main, with `version` the last release and the commit's date.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  makeBinaryWrapper,
  installShellFiles,
  fontconfig,
  freetype,
  libdrm,
  libgbm,
  libGL,
  libinput,
  libxkbcommon,
  pixman,
  seatd,
  udev,
  wayland,
  libx11,
  libxcursor,
  libxi,
  libxrandr,
  xwayland,
}:

let
  # Loaded with dlopen rather than linked: EGL, for every backend, and what the nested winit
  # backend needs inside a Wayland or X11 session.
  runtimeLibraries = [
    libGL
    libxkbcommon
    wayland
    libx11
    libxcursor
    libxi
    libxrandr
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "canoe";
  version = "0.7.0-beta.3-unstable-2026-11-30";

  # What the fork carries on upstream's main:
  # - Canoe keeps the mode the console left on the monitor, so its first frame is a page flip
  #   rather than a modeset: zebul's console runs at 175Hz (`video=` in hosts/zebul/boot.nix), and
  #   the monitor's preferred mode is 60Hz.
  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "canoe";
    rev = "da38f26a30d370e93db94cb151a2e4d9c528cb71";
    hash = "sha256-/MJ7FqLTlhoF0PDBbKcv2Q71V5t77Bu8gIKBE7xaX0M=";
  };

  cargoHash = "sha256-E9z0krSG/15ziMDd4v8PUYzkVMeFrGEFci2Hg8ldUqI=";

  nativeBuildInputs = [
    pkg-config
    makeBinaryWrapper
    installShellFiles
  ];

  buildInputs = [
    fontconfig
    freetype
    libdrm
    libgbm
    libinput
    libxkbcommon
    pixman
    seatd
    udev
    wayland
  ];

  # The session file names this build of Canoe, so a display manager starts it without Canoe on its
  # PATH, and the portal routing for the "canoe" desktop goes next to it.
  postInstall = ''
    install -Dm644 contrib/canoe.desktop $out/share/wayland-sessions/canoe.desktop
    substituteInPlace $out/share/wayland-sessions/canoe.desktop \
      --replace-fail "Exec=canoe" "Exec=$out/bin/canoe"
    install -Dm644 contrib/canoe-portals.conf $out/share/xdg-desktop-portal/canoe-portals.conf

    installManPage canoe.1
  '';

  # Xwayland is looked up on PATH; one installed on the system comes first.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibraries} $out/bin/canoe
    wrapProgram $out/bin/canoe --suffix PATH : ${lib.makeBinPath [ xwayland ]}
  '';

  passthru.providedSessions = [ "canoe" ];

  meta = {
    description = "Stacking Wayland compositor with Win 3.x looks";
    homepage = "https://github.com/roblillack/canoe";
    changelog = "https://github.com/philiptaron/canoe/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "canoe";
  };
})

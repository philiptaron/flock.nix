# Canoe, a stacking Wayland compositor with Win 3.x looks. It's not in nixpkgs; this follows the
# package.nix in Canoe's own repository, building a release tag.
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
  version = "0.7.0-beta.3";

  src = fetchFromGitHub {
    owner = "roblillack";
    repo = "canoe";
    tag = "v${finalAttrs.version}";
    hash = "sha256-zUKTUbhbGgX1IJhXqHpUQhsFU8OVXqYfVA32n4GZhnA=";
  };

  # Patches we carry, exported from commits on the keep-current-mode branch of the `h` clone of
  # roblillack/canoe. To change one, or carry them to a new version:
  # 1. `h go roblillack/canoe` and `git switch keep-current-mode`; if that's gone,
  #    `git switch -c keep-current-mode v${finalAttrs.version}` and `git am` the patches here,
  # 2. commit a change, or rebase onto the new version's tag,
  # 3. and export them over the files here with
  #    `git -c format.signoff=false format-patch v${finalAttrs.version} --no-numbered --zero-commit --no-signature`.
  #
  # - 0001 keeps the mode the console left on the monitor, so canoe's first frame is a page flip
  #   rather than a modeset: zebul's console runs at 175Hz (`video=` in hosts/zebul/boot.nix), and
  #   the monitor's preferred mode is 60Hz.
  patches = [
    ./0001-udev-keep-the-mode-the-console-left-on-an-output.patch
  ];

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
    changelog = "https://github.com/roblillack/canoe/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "canoe";
  };
})

# Canoe, a stacking Wayland compositor with Win 3.x looks. It's not in nixpkgs; this follows the
# package.nix in Canoe's own repository.
#
# This builds philiptaron/canoe, a fork carrying our commits on roblillack/canoe's main, as
# overlays/default.nix describes.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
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
  version = "0.7.0-unstable-2026-12-26";

  # What the fork carries on upstream's main:
  # - Canoe keeps the mode the console left on the monitor, so its first frame is a page flip
  #   rather than a modeset: zebul's console runs at 160Hz (`video=` in hosts/zebul/boot.nix), and
  #   the monitor's preferred mode is 60Hz.
  # - Canoe's session runs it as the systemd user service canoe.service, which brings up
  #   graphical-session.target, so xdg-desktop-portal 1.21 and later starts.
  # - The build can name the Xwayland Canoe starts (CANOE_XWAYLAND_DIR), so Xwayland stays off the
  #   PATH of the programs Canoe launches.
  # - Canoe draws its own cursors, in the style of Windows 3.x, when nothing names a cursor theme.
  # - Canoe runs the programs it starts in systemd scopes of their own, and has a launcher of its
  #   own (`canoe launcher`) that lists Log Out, Power Off and Reboot after the applications.
  # - Windows close with Alt+F4 rather than Super+W, and windows that can't be resized open in the
  #   middle of their monitor.
  # - Canoe has edge resistance: while a window is moved or resized, its edges stop at the edges
  #   of the screen, of bars and of each monitor, and go on after 20 more pixels.
  # - Double-clicking a window edge grows the window to that edge of its monitor, up to any bar
  #   there. Double-clicking a corner grows both of its edges.
  # - Fullscreen windows are drawn in stack order, so a window raised over one (the launcher, a
  #   dialog) shows over it, and focusing another window no longer takes it out of fullscreen.
  # - Desktop icon labels turn white over a dark backdrop or black over a light one, where the
  #   theme's text color wouldn't read, such as an icon raised over a dark terminal.
  # - Canoe comes with icons for GTK programs: canoe-win3x, a theme of symbolic icons in the style of
  #   Windows 3.x, and in hicolor, where GTK looks whatever the theme, four that Ghostty asks for and
  #   GTK doesn't bundle.
  src = fetchFromGitHub {
    owner = "philiptaron";
    repo = "canoe";
    rev = "e49ec350a94aea9125419f923a72a9f2473e8e45";
    hash = "sha256-BIRSSFmzGyzn4JI2XcdwXD5+/uXtFyaensjGsaW+80U=";
  };

  cargoHash = "sha256-9yXyrxpK4N9xvTqrxLiALd9Fz/nM00wzUi2iQotDyow=";

  # Canoe starts this Xwayland, with its directory leading the PATH Xwayland starts with; the
  # programs Canoe launches keep the PATH Canoe was given.
  env.CANOE_XWAYLAND_DIR = "${lib.getBin xwayland}/bin";

  nativeBuildInputs = [
    pkg-config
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

  # The session file, canoe-session and canoe.service name this build of Canoe, so a display manager
  # and systemd start it without Canoe on their PATH, and the portal routing for the "canoe" desktop
  # goes next to it.
  postInstall = ''
    install -Dm644 contrib/canoe.desktop $out/share/wayland-sessions/canoe.desktop
    substituteInPlace $out/share/wayland-sessions/canoe.desktop \
      --replace-fail "Exec=canoe-session" "Exec=$out/bin/canoe-session"
    install -Dm755 contrib/canoe-session $out/bin/canoe-session
    substituteInPlace $out/bin/canoe-session \
      --replace-fail "exec canoe" "exec $out/bin/canoe"
    install -Dm644 contrib/canoe.service $out/lib/systemd/user/canoe.service
    substituteInPlace $out/lib/systemd/user/canoe.service \
      --replace-fail "ExecStart=canoe" "ExecStart=$out/bin/canoe"
    install -Dm644 contrib/canoe-shutdown.target $out/lib/systemd/user/canoe-shutdown.target
    install -Dm644 contrib/canoe-portals.conf $out/share/xdg-desktop-portal/canoe-portals.conf
    cp -rT contrib/icons $out/share/icons

    installManPage canoe.1
  '';

  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath runtimeLibraries} $out/bin/canoe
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

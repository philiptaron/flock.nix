# cage, the kiosk compositor ReGreet runs in, keeping the mode the console left on the monitor.
#
# cage sets each output to its preferred mode, which wlroots takes to be the EDID's preferred one:
# 3840x1600@60 on zebul's monitor. The console is at the kernel's `video=` mode, 3840x1600@175, so
# that first commit was a modeset and the screen blanked while the monitor resynced. With the
# patch, an output that comes up lit keeps the mode on its CRTC, and the first commit is a page
# flip. See hosts/zebul/graphics.md.
{ prev }:

prev.cage.overrideAttrs (old: {
  # Patches we carry, exported from commits on the keep-current-mode branch of the `h` clone of
  # cage-kiosk/cage. To change one, or carry them to a new version:
  # 1. `h go cage-kiosk/cage` and `git switch keep-current-mode`; if that's gone,
  #    `git switch -c keep-current-mode v${old.version}` and `git am` the patches here,
  # 2. commit a change, or rebase onto the new version's tag,
  # 3. and export them over the files here with
  #    `git -c format.signoff=false format-patch v${old.version} --no-numbered --zero-commit --no-signature`.
  patches = old.patches or [ ] ++ [ ./0001-output-keep-the-mode-the-output-is-already-showing.patch ];
})

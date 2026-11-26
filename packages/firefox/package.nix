# Firefox with a source patch that stops advertising automation to web content
# (navigator.webdriver), while leaving the Marionette and Remote Agent servers
# fully operational. Gated behind the `dom.webdriver.hide_from_content` pref
# (default false), so set it to true in about:config / a user.js to activate.
{
  ffmpeg-headless,
  firefox-unwrapped,
  lib,
  stdenv,
  wrapFirefox,
}:

let
  patched = firefox-unwrapped.overrideAttrs (prevAttrs: {
    patches = (prevAttrs.patches or [ ]) ++ [ ./navigator-hide-webdriver.patch ];

    # Without onnxruntime, which nixpkgs gives Firefox for its local models (translations and the
    # like), and the OpenVINO and OpenCV it brings. Firefox's ML engine then runs them on the
    # WebAssembly onnxruntime, its default backend anyway: the native one is only picked when
    # it's there (toolkit/components/ml/actors/MLEngineChild.sys.mjs). nixpkgs gives it on Linux
    # only, so elsewhere this changes nothing.
    configureFlags =
      let
        isOnnx = lib.hasPrefix "--with-onnx-runtime=";
      in
      if stdenv.hostPlatform.isLinux then
        assert lib.any isOnnx prevAttrs.configureFlags;
        lib.filter (flag: !isOnnx flag) prevAttrs.configureFlags ++ [ "--without-onnx-runtime" ]
      else
        prevAttrs.configureFlags;
  });
in
# The wrapper puts FFmpeg on the library path by its major version (`ffmpeg_9`), the full build,
# since Firefox loads libavcodec by soname. The headless build is the same release and is the
# system's `ffmpeg`, so Firefox gets that one instead of a second FFmpeg.
(wrapFirefox.override { ffmpeg_9 = ffmpeg-headless; }) patched { }

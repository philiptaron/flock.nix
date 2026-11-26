# nixpkgs builds FFmpeg twice: `ffmpeg-headless` for the likes of PipeWire, and `ffmpeg` with
# SDL (for ffplay), PulseAudio capture and VDPAU on top for FreeRDP and the command line.
# (Firefox's wrapper takes `ffmpeg_9`; packages/firefox gives it this one too.)
# This makes them one, the headless build, which sits lower in the graph, so only what's above
# `ffmpeg` is rebuilt.
{ ffmpeg-headless }:

ffmpeg-headless

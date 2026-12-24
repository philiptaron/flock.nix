# The client library llm-anthropic uses. One of its tests expected a refused connection where macOS
# gives none, so it failed there. The patch is from a commit in the `h` clone of
# anthropics/anthropic-sdk-python; overlays/default.nix says how to change it.
{ prev }:

prev.anthropic.overridePythonAttrs (old: {
  patches = old.patches or [ ] ++ [ ./0001-test-client-refuse-connections-on-macOS-too.patch ];
})

{ pkgs, perSystem, ... }:

# Build nix-eval-jobs against the same Nix as the rest of the system
# (perSystem.self.nix, currently 2.36). Upstream 2.35.4 doesn't compile
# against the 2.36 C++ API and there's no PR for it yet; nix-2.36.patch is
# upstream's unmerged `nix-next` branch ("Port to Nix master", ef72a5472550)
# rebased onto 2.35.4, plus the Logger noexcept/std::span<Field> changes.
# Drop the patch once a nix-eval-jobs release supporting Nix 2.36 lands.
# https://github.com/NixOS/nix-eval-jobs/compare/main...nix-next
(pkgs.nix-eval-jobs.override {
  nixComponents = perSystem.self.nix.libs;
}).overrideAttrs
  (old: {
    patches = (old.patches or [ ]) ++ [ ./nix-2.36.patch ];
  })

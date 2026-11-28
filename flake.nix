{
  description = "Philip Taron's flock of Nix configuration(s)";
  nixConfig.commit-lockfile-summary = "flake.nix: update the lockfile";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs";
  inputs.systems.url = "github:nix-systems/default";

  # My version of the h tool
  inputs.h.url = "github:philiptaron/h";
  inputs.h.inputs.nixpkgs.follows = "nixpkgs";
  inputs.h.inputs.systems.follows = "systems";

  # Colmena deploys the NixOS systems; its flake gives `lib.makeHive`. The tool is nixpkgs' colmena,
  # which packages/colmena holds to this same release.
  inputs.colmena.url = "github:nix-community/colmena/v0.5.0";
  inputs.colmena.inputs.nixpkgs.follows = "nixpkgs";
  inputs.colmena.inputs.stable.follows = "nixpkgs";
  inputs.colmena.inputs.flake-utils.inputs.systems.follows = "systems";

  # Vim plugins (flake = false means they're just source trees)
  inputs.vim-autoformat.url = "github:Chiel92/vim-autoformat";
  inputs.vim-autoformat.flake = false;

  inputs.vim-nix.url = "github:LnL7/vim-nix";
  inputs.vim-nix.flake = false;

  inputs.editorconfig-vim.url = "github:editorconfig/editorconfig-vim";
  inputs.editorconfig-vim.flake = false;

  inputs.promptline-vim.url = "github:edkolev/promptline.vim";
  inputs.promptline-vim.flake = false;

  inputs.vim-ripgrep.url = "github:jremmen/vim-ripgrep";
  inputs.vim-ripgrep.flake = false;

  inputs.vim-better-whitespace.url = "github:ntpeters/vim-better-whitespace";
  inputs.vim-better-whitespace.flake = false;

  inputs.vim-abolish.url = "github:tpope/vim-abolish";
  inputs.vim-abolish.flake = false;

  inputs.vim-dispatch.url = "github:tpope/vim-dispatch";
  inputs.vim-dispatch.flake = false;

  inputs.vim-endwise.url = "github:tpope/vim-endwise";
  inputs.vim-endwise.flake = false;

  inputs.vim-repeat.url = "github:tpope/vim-repeat";
  inputs.vim-repeat.flake = false;

  inputs.vim-surround.url = "github:tpope/vim-surround";
  inputs.vim-surround.flake = false;

  inputs.vim-unimpaired.url = "github:tpope/vim-unimpaired";
  inputs.vim-unimpaired.flake = false;

  inputs.vim-airline.url = "github:vim-airline/vim-airline";
  inputs.vim-airline.flake = false;

  inputs.vim-airline-themes.url = "github:vim-airline/vim-airline-themes";
  inputs.vim-airline-themes.flake = false;

  outputs =
    inputs:
    let
      inherit (inputs.nixpkgs) lib;

      overlay = import ./overlays/default.nix { inherit inputs; };

      systems = import inputs.systems;
      pkgsFor =
        system:
        import inputs.nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = [ overlay ];
        };
      eachSystem = f: lib.genAttrs systems (system: f (pkgsFor system));

      # The packages this flake defines, by the overlay's names, as the system can build them.
      packageNames = lib.attrNames (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./packages)
      );
      packagesOf =
        pkgs:
        lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) (
          lib.genAttrs (lib.filter (name: pkgs ? ${name}) packageNames) (name: pkgs.${name})
          // {
            darwin = pkgs.callPackage ./profiles/darwin { };
          }
        );

      # They take this flake's packages from `pkgs`, so they need the overlay.
      nixosModules = lib.mapAttrs' (
        name: _: lib.nameValuePair (lib.removeSuffix ".nix" name) ./modules/nixos/${name}
      ) (builtins.readDir ./modules/nixos);
    in
    {
      overlays.default = overlay;

      inherit nixosModules;

      # Every hosts/<name>/configuration.nix as the colmena node <name>. Each sets its own
      # `nixpkgs.hostPlatform` and `nixpkgs.config`, so `meta.nixpkgs` only gives the evaluator its
      # lib and NixOS. The overlay goes in `defaults` alone: colmena puts `meta.nixpkgs`' overlays
      # into every node too, and the two would stack.
      colmenaHive = inputs.colmena.lib.makeHive (
        {
          meta.nixpkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
          defaults = {
            nixpkgs.overlays = [ overlay ];
            # The options documentation evaluates its options with `pkgs.buildPackages.nix`, which
            # the overlay poisons, and nothing outside nixpkgs can pick a Nix for it. That takes
            # `man configuration.nix` and `nixos-help` with it.
            documentation.nixos.enable = false;

            # What `lib.nixosSystem` would set, which colmena calls eval-config.nix without.
            nixpkgs.flake.source = inputs.nixpkgs.outPath;
            system.nixos.versionSuffix = inputs.nixpkgs.lib.trivial.versionSuffix;
            system.nixos.revision = inputs.nixpkgs.rev;
          };
        }
        // lib.mapAttrs (host: _: { imports = [ ./hosts/${host}/configuration.nix ]; }) (
          lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts)
        )
      );

      # The colmena nodes are whole NixOS systems, for `nixos-rebuild` and the checks.
      nixosConfigurations = inputs.self.colmenaHive.nodes;

      # The whole package set, with the overlay, so `nix build .#<name>` reaches any of it.
      legacyPackages = eachSystem lib.id;

      packages = eachSystem packagesOf;

      # Every package as pkgs-<name>, its passthru.tests as pkgs-<name>-<test>, and every NixOS
      # system as nixos-<host>.
      checks = eachSystem (
        pkgs:
        let
          inherit (pkgs.stdenv.hostPlatform) system;
          testsOf =
            name: package:
            lib.mapAttrs' (test: lib.nameValuePair "pkgs-${name}-${test}") (
              lib.filterAttrs (
                _: test: lib.isDerivation test && lib.meta.availableOn pkgs.stdenv.hostPlatform test
              ) (package.passthru.tests or { })
            );
          systemsOn = lib.filterAttrs (_: nixos: nixos.pkgs.stdenv.hostPlatform.system == system);
        in
        lib.concatMapAttrs (name: package: { "pkgs-${name}" = package; } // testsOf name package) (
          packagesOf pkgs
        )
        // lib.mapAttrs' (
          host: nixos: lib.nameValuePair "nixos-${host}" nixos.config.system.build.toplevel
        ) (systemsOn inputs.self.nixosConfigurations)
      );

      formatter = eachSystem (pkgs: pkgs.nixfmt-tree);
    };
}

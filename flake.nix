{
  description = "Vnix - Vimified & Nixified Wezterm";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?rev=4f372415b1b75439a98891628f33bcd9a33c6c06";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nv = {
      url = "github:ar-at-localhost/nv/experimental";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wezterm = {
      url = "github:wezterm/wezterm/8066067decde29497e482f49e8cbf831b72e2f1a?dir=nix";
    };
  };

  outputs = {self, ...} @ inputs: let
    inherit (inputs.nixpkgs) lib;

    supportedSystems = [
      "x86_64-linux"
      "aarch64-linux"
    ];

    forEachSupportedSystem = f:
      lib.genAttrs supportedSystems (
        system:
          f {
            inherit inputs self system;

            pkgs = import inputs.nixpkgs {
              inherit system;
              overlays = [inputs.nv.overlays.default];
            };
          }
      );

    mkOutputs = pkgs: system: {
      dnix = pkgs.callPackage ./pkg.nix {
        inherit inputs system;
        sourceDir = builtins.getEnv "CWD";
      };

      vnix = pkgs.callPackage ./pkg.nix {
        inherit inputs system;
      };
    };
  in {
    checks = forEachSupportedSystem (
      {
        pkgs,
        system,
        ...
      }:
        (mkOutputs pkgs system)
        // (import ./tests {
          inherit pkgs inputs self system;
        })
    );

    formatter = forEachSupportedSystem (
      {pkgs, ...}: pkgs.alejandra
    );

    devShells = forEachSupportedSystem (
      {pkgs, ...}: {
        default = pkgs.mkShell {
          packages = with pkgs; [lux-cli lua51Packages.lux-lua alejandra markdownlint-cli2 oxfmt];
        };
      }
    );

    overlays.default = _: prev: (let
      outputs = mkOutputs prev prev.system;
    in {
      inherit (outputs) yalms;
      vimPlugins =
        prev.vimPlugins
        // {
          yalms = outputs.vimPlugin;
        };
    });

    packages = forEachSupportedSystem (
      {
        pkgs,
        system,
        ...
      }:
        mkOutputs pkgs system
    );

    homeModules.vnix = {
      config,
      lib,
      pkgs,
      ...
    }:
      import ./home-manager.nix {
        inherit config lib pkgs inputs;
        system = pkgs.stdenv.hostPlatform.system;
      };
  };
}

{
  description = "Vnix - Vimified & Nixified Wezterm";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs";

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

    mkOutputs = pkgs: {
      vnix = pkgs.callPackage ./pkg.nix {
        inherit inputs;
      };
    };
  in {
    checks = forEachSupportedSystem (
      {
        pkgs,
        system,
        ...
      }:
        (mkOutputs pkgs)
        // {
          home-manager = import ./tests/home-manager.nix {
            inherit pkgs inputs system;
          };
        }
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

    overlays.default = final: prev: (let
      outputs = mkOutputs prev;
    in {
      inherit (outputs) yalms;
      vimPlugins =
        prev.vimPlugins
        // {
          yalms = outputs.vimPlugin;
        };
    });

    packages = forEachSupportedSystem (
      {pkgs, ...}: mkOutputs pkgs
    );

    homeManagerModules.default = ./home-manager.nix;
  };
}

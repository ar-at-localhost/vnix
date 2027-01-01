{
  config,
  inputs,
  lib,
  pkgs,
  system,
  ...
}: let
  vc = config.programs.vnix;

  strToNull = s:
    if s == null
    then "nil"
    else "\"${s}\"";

  intToNull = i:
    if i == null
    then "nil"
    else toString i;

  listToLua = l:
    if l == null || l == []
    then "nil"
    else "{ ${lib.concatStringsSep ", " (map (s: "\"${s}\"") l)} }";

  vnixLib = import ./lib.nix {inherit lib;};
  inherit (vnixLib) mkOrgType mkSpecOption resolveDomain;

  org = lib.mkOption {
    description = "Org mode configuration";
    type = mkOrgType {};
    default = {};
  };

  weztermConfig = opts: let
    beforeLua =
      if opts.extraLuaBefore != null
      then opts.extraLuaBefore
      else "";

    afterLua =
      if opts.extraLuaAfter != null
      then opts.extraLuaAfter
      else "";

    inherit (opts) pluginConfig;
    colorScheme = opts.pluginConfig.colorScheme or "Latte";

    vnixDir =
      if opts.dev
      then "dnix"
      else opts.pluginConfig.vnix_dir;
  in ''
    local wezterm = require("wezterm")
    local config = wezterm.config_builder()
    config.color_scheme = "Catppuccin ${colorScheme}"
    config.automatically_reload_config = true

    -- [[BEGIN EXTRA CONFIG LUA BEFORE]]
    do
      ${beforeLua}
    end
    -- [[END EXTRA CONFIG LUA BEFORE]]

    local vnix = require("vnix")
    vnix.apply_to_config(config, {
      dev = ${
      if opts.dev
      then "true"
      else "false"
    },
      vnix_dir = "${vnixDir}",
      specs_file = ${strToNull pluginConfig.specs_file},
      status_update_interval = ${intToNull pluginConfig.status_update_interval},
      org = {
        break_types = ${listToLua pluginConfig.org.break_types},
        checkin_task = ${strToNull pluginConfig.org.checkin_task},
        exports_dir = ${strToNull pluginConfig.org.exports_dir},
      }
    })

    -- [[BEGIN EXTRA CONFIG LUA AFTER]]
    do
      ${afterLua}
    end
    -- [[END EXTRA CONFIG LUA AFTER]]

    return config
  '';
in {
  options.programs.vnix = {
    enable = lib.mkEnableOption "Vnix terminal multiplexer";

    dev = lib.mkOption {
      default = {enable = false;};
      description = "Vnix development setup";

      type = lib.types.submodule {
        options = {
          inherit org;
          enable = lib.mkEnableOption "Enable vnix development setup";

          sourceDir = lib.mkOption {
            type = lib.types.str;
            description = "Path to vnix source directory";
          };

          specs = mkSpecOption {};
        };
      };
    };

    extraLuaBefore = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Extra Lua configuration before vnix plugin";
    };

    extraLuaAfter = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Extra Lua configuration after vnix plugin";
    };

    extraNixvimConfig = lib.mkOption {
      default = {};

      description = ''
        Additional Nixvim configuration.

        Must be a valid Nixvim module.
      '';

      type = lib.types.anything;
      example = lib.literalExpression ''
        {lib, ...}: {
          colorscheme = lib.mkForce "default";
        }
      '';
    };

    pluginConfig = lib.mkOption {
      type = lib.types.submodule {
        options = {
          inherit org;

          dev = lib.mkOption {
            description = "Vnix development setup (dnix)";

            type = lib.types.submodule {
              options = {
                inherit org;
                enable = lib.mkEnableOption "Enable vnix development setup";

                sourceDir = lib.mkOption {
                  type = lib.types.str;
                  description = "Path to vnix source directory";
                };

                specs = mkSpecOption {
                  layout = "dev";
                };
              };
            };

            default = {
              enable = false;
            };
          };

          vnix_dir = lib.mkOption {
            type = lib.types.str;
            default = ".vnix";
            description = "Vnix directory (relative to files)";
          };

          specs_file = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = "vnix.json";
            description = "Primary definition file  (relative to `vnix_dir` or absolute). Can be Nix module's path.";
          };

          status_update_interval = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "Status update interval in milliseconds";
          };

          colorScheme = lib.mkOption {
            type = lib.types.str;
            default = "Latte";
            description = "Catppuccin color scheme flavor used by the WezTerm config";
          };

          nvim-extra-config =
            lib.mkOption {
              description = "
          Extra configuration for Nvim (Nixvim attrset)
          This will be merged to nixvim configuration used by Vnix.
        ";
              type = lib.types.anything;
              default = {};
            };

          specs = mkSpecOption {};
        };
      };

      default = {};
      description = "Vnix Wezterm plugin configuration";
    };

    xdgAutostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Create auto start desktop entry.";
    };
  };

  config = let
    vnixDesktop = pkgs.makeDesktopItem {
      name = "vnix";
      desktopName = "Vnix";
      genericName = "Vnix";
      comment = "Vnix (Wezterm Terminal)";
      exec = "vnix";
      icon = "terminal";
      terminal = false;
      startupNotify = false;
      categories = ["Utility" "System" "TerminalEmulator"];
    };
  in
    lib.mkIf vc.enable {
      home = {
        file =
          {
            ".config/autostart/vnix.desktop" = lib.mkIf vc.xdgAutostart {
              source = "${vnixDesktop}/share/applications/vnix.desktop";
            };

            ".vnix/vnix.json".text = builtins.toJSON {
              domains = builtins.mapAttrs (_: resolveDomain) vc.pluginConfig.specs.domains;
            };

            ".vnix/wezterm.lua".text = weztermConfig (vc
              // {
                dev = false;
              });
          }
          // (
            if vc.dev != null && vc.dev.enable
            then {
              ".dnix/vnix.json".text = builtins.toJSON {
                domains = builtins.mapAttrs (_: resolveDomain) vc.dev.specs.domains;
              };
              ".dnix/wezterm.lua".text = weztermConfig (vc
                // {
                  dev = true;
                });
            }
            else {}
          );

        packages =
          [
            vnixDesktop
            (import ./pkg.nix {
              inherit inputs pkgs system;
              inherit (vc.pluginConfig) vnix_dir org;
              extraNixvimModules = [vc.extraNixvimConfig];
            })
          ]
          ++ lib.optionals vc.dev.enable [
            (import ./pkg.nix {
              inherit inputs pkgs system;
              inherit (inputs) nixvim;
              inherit (vc.dev) org sourceDir;
              extraNixvimModules = [vc.extraNixvimConfig vc.pluginConfig.nvim-extra-config];
            })
          ];
      };
    };
}

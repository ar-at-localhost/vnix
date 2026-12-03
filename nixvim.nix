{
  inputs,
  lib,
  org,
  name,
  nvim-extra-config ? {},
  pkgs,
  system,
  sourceDir ? null,
  ...
}: let
  inherit (inputs) nixvim nv;
in
  nixvim.legacyPackages.${system}.makeNixvimWithModule {
    inherit pkgs;

    extraSpecialArgs = {
      inherit inputs;
    };

    module = let
      dev = sourceDir != null;
    in
      {
        imports = [
          nv.nixvimModules.default
          nv.nixvimModules.xtras.default
        ];

        nv = {
          xtras = {
            orgmode.enable = true;
            ldx.enable = dev;
            tw.enable = true;
            yalms.enable = true;
          };
        };

        plugins = let
          orgnomicsOpts = let
            autocheck = org.autocheck or null;
            autocheck' = autocheck != null;
          in {
            enable = true;
            settings = {
              pickers = true;
              capture_win = true;
              clock =
                {
                  org_dir = "~/.${name}/orgfiles";
                }
                // lib.optionalAttrs autocheck' {
                  autocheck = {
                    enable = lib.mkForce true;
                    remind_before = org.autocheck.reminder;
                    "in" = org.autocheck."in";
                    "out" = org.autocheck.out;
                  };
                };
            };
          };
        in
          {
            orgnomics = orgnomicsOpts;

            snacks.settings = {
              dashboard = {
                enable = lib.mkForce false;
                sections = {
                  section = "header";
                };
              };

              util.enable = true;
            };
          }
          // (lib.optionalAttrs dev {
            ldx.settings = {
              plugins = let
                mkPath = name:
                # lua
                ''
                  (function ()
                    return vim.fn.expand("${sourceDir}/apps/${name}")
                  end)
                '';
              in {
                orgnomics = {
                  path.__raw = mkPath "orgnomics";
                  opts = orgnomicsOpts;
                };

                tw.path.__raw = mkPath "tw";
              };
            };
          });

        keymaps = [
          {
            mode = "n";
            key = "<leader>vc";
            action = "<cmd>Vnix close<CR>";
            options.desc = "Close";
          }
          {
            mode = "n";
            key = "<leader>vs";
            action = "<cmd>Vnix switch<CR>";
            options.desc = "Switch / Search";
          }
          {
            mode = "n";
            key = "<leader>vv";
            action = "<cmd>Vnix<CR>";
            options.desc = "Dashboard";
          }
        ];

        extraConfigLua = ''
          require("nvim.setup")
        '';
      }
      // nvim-extra-config;
  }

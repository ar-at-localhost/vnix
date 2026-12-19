{
  inputs,
  pkgs,
  self,
  system,
  ...
}: let
  inherit (inputs) home-manager;
in {
  e2e = pkgs.testers.nixosTest {
    name = "e2e";

    nodes = {
      m1 = _: {
        imports = [
          home-manager.nixosModules.home-manager
        ];

        boot.initrd.kernelModules = ["virtio_gpu"];

        home-manager = {
          backupFileExtension = "backup";
          useGlobalPkgs = true;
          useUserPackages = true;

          extraSpecialArgs = {
            inherit pkgs inputs self system;
          };

          sharedModules = [
            {
              imports = [self.homeModules.default];
              home.stateVersion = "26.05";
              programs.vnix.enable = true;
            }
          ];

          users.vnix = {
            home.homeDirectory = "/home/vnix";
            programs.vnix.pluginConfig.specs.domains.local.workspaces = [
              {
                name = "w1";
                layout = {
                  name = "dev";
                  opts.name = "w1";
                };
              }
            ];
          };
        };

        services.cage = {
          enable = true;

          environment = {
            LIBGL_ALWAYS_SOFTWARE = "1";
            WLR_RENDERER = "pixman";
          };

          program = "/etc/profiles/per-user/vnix/bin/vnix";
          user = "vnix";
        };

        system.stateVersion = "26.05";

        systemd.services.cage-tty1 = {
          wants = ["home-manager-vnix.service"];
          after = ["home-manager-vnix.service"];

          serviceConfig = {
            Restart = "on-failure";
            RestartSec = 5;
          };
        };

        users.users.vnix = {
          extraGroups = ["wheel"];
          isNormalUser = true;
          uid = 1000;
        };

        virtualisation.qemu.options = ["-vga none" "-device" "virtio-gpu-pci"];
      };
    };
  };
}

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

    containers = {
      m1 = _: {
        imports = [
          home-manager.nixosModules.home-manager
        ];

        services.displayManager = {
          autoLogin = {
            enable = true;
            user = "vnix";
          };
        };

        users.users.vnix = {
          extraGroups = ["wheel"];
          isNormalUser = true;
          uid = 1000;
        };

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

        system.stateVersion = "26.05";
      };
    };

    testScript = ''
      start_all()
      m1.wait_for_unit("default.target")
      # m1.fail("su -- root -c 'which vnix'")
      # m1.succeed("su -- vnix -c 'which vnix'")
      # m1.succeed("su -- vnix -c 'vnix'")
    '';
  };
}

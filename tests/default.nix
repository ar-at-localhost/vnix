args: let
  inherit (args.pkgs) lib;
  args' =
    args
    // {
      inherit lib;
    };
in
  (import ./home-manager.nix args') // (import ./e2e.nix args')

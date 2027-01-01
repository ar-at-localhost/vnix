args: let
  inherit (args.pkgs) lib;
  args' =
    args
    // {
      inherit lib;
    };
in
  import ./home-manager.nix args'

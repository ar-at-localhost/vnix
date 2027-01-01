args: let
  inherit (args.pkgs) lib;
  args' =
    args
    // {
      inherit lib;
    };
in {
  home-manager = import ./home-manager.nix args';
}

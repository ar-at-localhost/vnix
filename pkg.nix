{
  extraNixvimModules ? [],
  inputs,
  /*
  Path to dev repo directory
  */
  sourceDir ? null,
  org ? {},
  pkgs,
  system,
  /*
  Optional override for the WezTerm package. Defaults to the pin from
  this flake's `wezterm` input so consumers never need to supply it.
  */
  weztermPackage ? inputs.wezterm.packages.${system}.default,
  ...
}: let
  constants = import ./constants.nix;
  isDev = sourceDir != null;

  name =
    if isDev
    then "dnix"
    else "vnix";

  app_id = constants.app_id.${name};

  vnixHome =
    if isDev
    then "$HOME/.dnix"
    else "$HOME/.vnix";

  vnix-nvim = import ./nixvim.nix {
    inherit inputs system pkgs name org sourceDir;
    inherit (pkgs) lib;
    extraModules = extraNixvimModules;
  };

  inherit ((import ./version.nix)) version;

  yalms =
    if isDev
    then "${sourceDir}/apps/yalms"
    else pkgs.vimPlugins.yalms;

  devPluginLuaPath =
    pkgs.lib.optionalString isDev
    "${sourceDir}/apps/orgnomics/lua/?.lua;${sourceDir}/apps/orgnomics/lua/?/init.lua;";

  wezterm-vnix = import ./wezterm/package.nix {inherit weztermPackage;};
  weztermBin = "${wezterm-vnix}/bin";
  weztermExec = pkgs.writeShellScriptBin name ''
    export WEZTERM_CONFIG_FILE="${vnixHome}/wezterm.lua"
    export VNIX_SOCK_DIR="/run/user/$(id -u)/${name}"
    export VNIX_DIR="${vnixHome}"
    mkdir -p $VNIX_SOCK_DIR
    rm -f ${vnixHome}/runtime.json ${vnixHome}/req.json ${vnixHome}/message.addr
    ${weztermBin}/wezterm start --workspace ${app_id} --always-new-process -- \
      ${pkgs.zsh}/bin/zsh -lc "while true; do cd $VNIX_DIR && ${name}-nvim --listen $VNIX_SOCK_DIR/vnix.sock +'Vnix setup'; done"
  '';
in
  pkgs.stdenv.mkDerivation
  {
    pname = name;
    inherit version;
    buildInputs = [pkgs.makeWrapper wezterm-vnix vnix-nvim];
    src = builtins.path {
      path = ./lua;
      name = "${name}-lua";
    };
    dontUnpack = true;
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/bin $out/lua
      cp -rf $src/. $out/lua/

      makeWrapper ${vnix-nvim}/bin/nvim \
      $out/bin/${name}-nvim \
      --prefix LUA_PATH ";" ${
        if isDev
        then ''"${devPluginLuaPath}${sourceDir}/apps/vnix/lua/?.lua;${sourceDir}/apps/vnix/lua/?/init.lua;"''
        else ''"$out/lua/?.lua;$out/lua/?/init.lua;"''
      }

      makeWrapper ${weztermExec}/bin/${name} $out/bin/${name} \
      --prefix LUA_PATH ";" ${
        if isDev
        then ''"${devPluginLuaPath}${sourceDir}/apps/vnix/lua/?.lua;${sourceDir}/apps/vnix/lua/?/init.lua;${yalms}/lua/?.lua;${yalms}/lua/init.lua;${yalms}/lua/?/?.lua;"''
        else ''"$out/lua/?.lua;$out/lua/?/init.lua;${yalms}/lua/?.lua;${yalms}/lua/init.lua;${yalms}/lua/?/?.lua;" ''
      } ${
        if isDev
        then ''--set VNIX_PLUGIN_DIR "${sourceDir}"''
        else ""
      }
    '';
  }

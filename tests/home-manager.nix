{
  pkgs,
  inputs,
  system,
  ...
}: let
  inherit (pkgs) lib;
  hmModule = ../home-manager.nix;

  mkTest = name: testModule: let
    evaluated = lib.evalModules {
      specialArgs = {inherit inputs pkgs system;};
      modules = [
        hmModule
        ({lib, ...}: {
          options = {
            home.file = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = {};
              description = "Stub for home-manager home.file";
            };
            home.packages = lib.mkOption {
              type = lib.types.listOf lib.types.anything;
              default = [];
              description = "Stub for home-manager home.packages";
            };
            nmt.script = lib.mkOption {
              type = lib.types.str;
              default = "";
              description = "Test assertions (nmt-style script).";
            };
          };
        })
        testModule
      ];
    };

    homeFiles = pkgs.runCommandLocal "hm-test-home-files-${name}" {} (
      ''
        mkdir -p "$out"
      ''
      + lib.concatStringsSep "\n" (lib.mapAttrsToList (fileName: file: let
          safeName = lib.escapeShellArg fileName;
        in ''
          target="$out/"${safeName}
          mkdir -p "$(dirname "$target")"
          ${
            if file ? text
            then "cp ${pkgs.writeText "hm-test-${lib.replaceStrings ["/" " "] ["-" "-"] fileName}" file.text} \"$target\""
            else if file ? source
            then "ln -s ${file.source} \"$target\""
            else "touch \"$target\""
          }
        '')
        evaluated.config.home.file)
    );
  in
    pkgs.runCommandLocal "home-manager-test-${name}" {
      inherit homeFiles;
    } ''
      set -euo pipefail

      ln -s "$homeFiles" home-files

      assertFileExists() {
        local path="$1"
        if [[ ! -e "$path" ]]; then
          echo "FAIL: expected file to exist: $path"
          exit 1
        fi
      }

      assertFileNotExists() {
        local path="$1"
        if [[ -e "$path" ]]; then
          echo "FAIL: expected file to not exist: $path"
          exit 1
        fi
      }

      assertFileContains() {
        local path="$1"
        local needle="$2"
        if ! grep -Fq -- "$needle" "$path"; then
          echo "FAIL: expected $path to contain:"
          echo "  $needle"
          echo "---- file contents ----"
          cat "$path"
          echo "-----------------------"
          exit 1
        fi
      }

      assertFileRegex() {
        local path="$1"
        local pattern="$2"
        if ! grep -qE -- "$pattern" "$path"; then
          echo "FAIL: expected $path to match regex:"
          echo "  $pattern"
          echo "---- file contents ----"
          cat "$path"
          echo "-----------------------"
          exit 1
        fi
      }

      assertFileContent() {
        local path="$1"
        local expected="$2"
        if ! diff -u "$expected" "$path"; then
          echo "FAIL: file content mismatch: $path"
          exit 1
        fi
      }

      # shellcheck disable=SC1090
      ${evaluated.config.nmt.script}

      touch "$out"
    '';

  tests = {
    basic = mkTest "basic" ./home-manager/basic.nix;
    custom = mkTest "custom" ./home-manager/custom.nix;
    dev = mkTest "dev" ./home-manager/dev.nix;
    disabled = mkTest "disabled" ./home-manager/disabled.nix;
  };
in
  pkgs.linkFarm "home-manager-tests" (lib.mapAttrsToList (name: path: {
      inherit name path;
    })
    tests)

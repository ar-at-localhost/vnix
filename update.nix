{pkgs, ...}: let
  inherit (pkgs) pog;
  version = "0.1.0";

  flags = {
    workspace = {
      name = "workspace";
      description = "Path to the wezterm workspace clone";
      default = "$HOME/workspaces/wezterm";
    };
    arnos = {
      name = "arnos";
      description = "Path to the arnos repository";
      default = "$HOME/workspaces/arnos";
    };
  };
in
  pog.pog {
    name = "vnix-updater";
    description = "Rebase the wezterm vnix branch onto a new upstream revision and regenerate the patch";
    inherit version;
    flags = [flags.workspace flags.arnos];
    arguments = [
      {
        name = "REF";
        description = "Upstream ref to rebase the vnix branch onto (default: <remote>/main)";
      }
    ];
    runtimeInputs = [pkgs.git];

    script = ''
        set -euo pipefail

        arnos="''${arnos:-$ARNOS_REPO}"

        git_dir="$(git -C "$workspace" rev-parse --git-dir 2>/dev/null)" || {
          echo "error: not a git repo: $workspace (set --workspace)" >&2
          exit 1
        }

        cd "$workspace"

        if [[ "$(git branch --show-current)" != "vnix" ]]; then
          echo "error: please check out the \`vnix' branch first" >&2
          exit 1
        fi

        if [[ -n "$(git status --porcelain)" ]]; then
          echo "error: working tree is dirty; commit or stash your changes first" >&2
          exit 1
        fi

        if [[ -d "$git_dir/rebase-merge" || -d "$git_dir/rebase-apply" ]]; then
          echo "error: a rebase is already in progress" >&2
          echo "  resolve conflicts, then: git rebase --continue" >&2
          echo "  or to start over:          git rebase --abort" >&2
          echo "  then re-run this command." >&2
          exit 1
        fi

        if git remote get-url upstream >/dev/null 2>&1; then
          remote="upstream"
        else
          remote="origin"
        fi

        git fetch "$remote" --tags

        ref="''${1:-$remote/main}"

        if ! git rev-parse --verify "$ref" >/dev/null 2>&1; then
          echo "error: cannot resolve ref: $ref" >&2
          exit 1
        fi

        # If the branch already sits on top of ref (e.g. the user resolved a
        # conflict and continued manually), skip the rebase entirely.
        if git merge-base --is-ancestor "$ref" vnix 2>/dev/null; then
          echo "> vnix is already based on $ref; skipping rebase"
        else
          old_base="$(git rev-parse vnix-base 2>/dev/null \
            || git merge-base "$ref" vnix || true)"

          if [[ -z "$old_base" ]]; then
            echo "error: cannot determine the current base of \`vnix'" >&2
            echo "  tip: git tag vnix-base <rev> then re-run" >&2
            exit 1
          fi

          echo "> rebasing vnix onto $ref (base: $old_base)"
          if ! git rebase --onto "$ref" "$old_base" vnix >/dev/null; then
            echo "error: rebase onto $ref had conflicts; resolve manually:" >&2
            echo "  git add <resolved files> && git rebase --continue" >&2
            echo "  then re-run this command." >&2
            exit 1
          fi
        fi

        # Tag must point at the new base so patch diffs are correct, even when we
        # skipped the rebase (user continued manually and the tag went stale).
        git tag -f vnix-base "$(git rev-parse "$ref")"

        echo "> regenerating patch"
        patch_file="$arnos/apps/vnix/wezterm/vnix.patch"
        if ! git diff vnix-base..vnix > "$patch_file"; then
          echo "error: git diff failed" >&2
          exit 1
        fi
        if [[ ! -s "$patch_file" ]]; then
          echo "error: vnix produced an empty diff over vnix-base" >&2
          echo "  the changes may have landed upstream" >&2
          exit 1
        fi
        echo "  regenerated vnix.patch"

        echo "> updating apps/vnix/wezterm/version.nix"
        ref_hash="$(git rev-parse "$ref")"
        ref_date="$(git show -s --format=%cs "$ref")"
        ref_desc="$ref"
        mkdir -p "$arnos/apps/vnix/wezterm"
        cat > "$arnos/apps/vnix/wezterm/version.nix" <<EOF
      {
        # Informational record of the WezTerm pin used for wezterm-vnix.
        #
        # The authoritative pin is the flake input \`wezterm\` in ../../../../flake.nix
        # (locked in ../../../../flake.lock). Updated by \`nix run .#vnix-updater\`;
        # see apps/vnix/README.md.
        rev = "$ref_hash"; # $ref_date
        version = "0-unstable-$ref_date";
      }
      EOF

        echo
        echo "done."
        echo
        echo "Next steps (in $arnos):"
        git -C "$arnos" status --short -- apps/vnix/wezterm | sed 's/^/  /' || true
        echo
        echo "  git commit -m \"chore(vnix): regenerate wezterm patch against $ref_desc\""
        echo "  nix flake lock --update-input wezterm"
        echo "  nix build .#packages.x86_64-linux.vnix"
    '';
  }

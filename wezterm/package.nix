{
  # WezTerm as built by WezTerm's own flake (see flake.nix input `wezterm`).
  # Frozen via flake.lock; bump manually, never via nixpkgs.
  # See apps/vnix/README.md for the update workflow.
  weztermPackage,
}:
weztermPackage.overrideAttrs (old: {
  pname = "wezterm-vnix";

  patches = (old.patches or []) ++ [./vnix.patch ./0001-fix-remove-laps-reference.patch];
})

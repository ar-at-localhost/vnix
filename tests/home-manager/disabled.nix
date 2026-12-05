{...}: {
  programs.vnix.enable = false;

  nmt.script = ''
    assertFileNotExists home-files/.vnix/vnix.json
    assertFileNotExists home-files/.vnix/wezterm.lua
    assertFileNotExists home-files/.config/autostart/vnix.desktop
  '';
}

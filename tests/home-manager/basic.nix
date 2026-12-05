{...}: {
  programs.vnix.enable = true;

  nmt.script = ''
    assertFileExists home-files/.vnix/vnix.json
    assertFileExists home-files/.vnix/wezterm.lua
    assertFileNotExists home-files/.config/autostart/vnix.desktop

    assertFileContains home-files/.vnix/vnix.json '"name":"local"'
    assertFileContains home-files/.vnix/vnix.json '"name":"Home"'

    assertFileContains home-files/.vnix/wezterm.lua 'config.color_scheme = "Catppuccin Latte"'
    assertFileContains home-files/.vnix/wezterm.lua 'dev = false,'
    assertFileContains home-files/.vnix/wezterm.lua 'vnix_dir = ".vnix",'
    assertFileContains home-files/.vnix/wezterm.lua 'specs_file = "vnix.json",'
    assertFileContains home-files/.vnix/wezterm.lua 'status_update_interval = nil,'
    assertFileContains home-files/.vnix/wezterm.lua 'break_types = { "Time-Off" },'
    assertFileContains home-files/.vnix/wezterm.lua 'checkin_task = "No active task",'
    assertFileContains home-files/.vnix/wezterm.lua 'exports_dir = "",'
  '';
}

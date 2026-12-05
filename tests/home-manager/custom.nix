{...}: {
  programs.vnix = {
    enable = true;
    xdgAutostart = true;
    extraLuaBefore = "-- before-hook";
    extraLuaAfter = "-- after-hook";
    pluginConfig = {
      vnix_dir = ".custom-vnix";
      specs_file = "specs.json";
      status_update_interval = 250;
      colorScheme = "Mocha";
      org = {
        break_types = ["Lunch" "Off"];
        checkin_task = "Inbox";
        exports_dir = "/tmp/exports";
      };
    };
  };

  nmt.script = ''
    assertFileExists home-files/.vnix/vnix.json
    assertFileExists home-files/.vnix/wezterm.lua
    assertFileExists home-files/.config/autostart/vnix.desktop

    assertFileContains home-files/.vnix/wezterm.lua 'config.color_scheme = "Catppuccin Mocha"'
    assertFileContains home-files/.vnix/wezterm.lua 'vnix_dir = ".custom-vnix",'
    assertFileContains home-files/.vnix/wezterm.lua 'specs_file = "specs.json",'
    assertFileContains home-files/.vnix/wezterm.lua 'status_update_interval = 250,'
    assertFileContains home-files/.vnix/wezterm.lua 'break_types = { "Lunch", "Off" },'
    assertFileContains home-files/.vnix/wezterm.lua 'checkin_task = "Inbox",'
    assertFileContains home-files/.vnix/wezterm.lua 'exports_dir = "/tmp/exports",'
    assertFileContains home-files/.vnix/wezterm.lua '-- before-hook'
    assertFileContains home-files/.vnix/wezterm.lua '-- after-hook'
  '';
}

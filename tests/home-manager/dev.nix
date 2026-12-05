{...}: {
  programs.vnix = {
    enable = true;
    dev = {
      enable = true;
      sourceDir = "/tmp/vnix-src";
    };
  };

  nmt.script = ''
    assertFileExists home-files/.vnix/vnix.json
    assertFileExists home-files/.vnix/wezterm.lua
    assertFileExists home-files/.dnix/vnix.json
    assertFileExists home-files/.dnix/wezterm.lua

    assertFileContains home-files/.dnix/wezterm.lua 'dev = true,'
    assertFileContains home-files/.dnix/wezterm.lua 'vnix_dir = "dnix",'
    assertFileContains home-files/.vnix/wezterm.lua 'dev = false,'
  '';
}

{lib}: let
  # Option helpers
  mkNameOption = description:
    lib.mkOption {
      inherit description;
      type = lib.types.str;
    };

  mkCwdOption = _:
    lib.mkOption {
      description = "Current working directory";
      type = lib.types.str;
      default = "";
    };

  mkBoolOption = {
    description,
    default,
  }:
    lib.mkOption {
      inherit description default;
      type = lib.types.bool;
    };

  mkSizeOption = _:
    lib.types.submodule {
      options = {
        width = lib.mkOption {
          description = "Width";
          type = lib.types.int;
          default = 50;
        };
        height = lib.mkOption {
          description = "Height";
          type = lib.types.int;
          default = 50;
        };
        relative = lib.mkOption {
          description = "If true, treat width / height as relative %";
          type = lib.types.bool;
          default = true;
        };
      };
    };

  # Types

  mkPaneType = description:
    lib.types.submodule {
      options = {
        name = mkNameOption {inherit description;};
        cwd = mkCwdOption {};
        cmd = lib.mkOption {
          description = ''Command to execute (add ":" at beginning to make it paste only.)'';
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        right = lib.mkOption {
          description = "Right split";
          type = lib.types.nullOr (mkPaneType {description = "Right split";});
          default = null;
        };
        bottom = lib.mkOption {
          description = "Bottom split";
          type = lib.types.nullOr (mkPaneType {description = "Bottom split";});
          default = null;
        };
        first_split = lib.mkOption {
          description = "Which split to apply first? (defaults to `right` or the only defined.)";
          type = lib.types.enum ["right" "bottom" ""];
          default = "";
        };
        size = lib.mkOption {
          description = "Pane size";
          type = mkSizeOption {};
          default = {};
        };
      };
    };

  mkTabType = _:
    lib.types.submodule (
      {config, ...}: {
        options = {
          name = mkNameOption {description = "Tab name";};
          cwd = mkCwdOption {};
          pane = lib.mkOption {
            description = "Tab pane";
            type = mkPaneType {description = "Tab pane";};
            default = {};
          };
          lazy = mkBoolOption {
            description = "Lazy load tab";
            default = false;
          };
        };

        config = {
          pane = lib.mkDefault {inherit (config) name;};
        };
      }
    );

  mkWorkspaceType = _:
    lib.types.submodule {
      options = {
        name = mkNameOption {description = "Workspace Name";};
        layout = lib.mkOption {
          description = "Workspace layout";
          type = mkLayoutOption {};
          default = null;
        };
        tabs = lib.mkOption {
          description = "Tabs List";
          type = lib.types.listOf (mkTabType {});
          default = [];
        };
        cwd = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        env = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = {};
        };
        lazy = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
      };
    };

  mkDomainType = _:
    lib.types.submodule {
      options = {
        name = lib.mkOption {
          type = lib.types.str;
          default = "local";
          description = "Domain Name";
        };

        host = lib.mkOption {
          type = lib.types.nullOr (lib.types.submodule {
            options = {
              socket_path = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
              };

              remote_address = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
              };

              username = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
              };

              port = lib.mkOption {
                type = lib.types.nullOr lib.types.int;
                default = null;
              };
            };
          });
          default = null;
        };

        workspaces = lib.mkOption {
          description = "Workspaces definition";
          type = lib.types.listOf (mkWorkspaceType {});
          default = [];
        };

        lazy = lib.mkOption {
          type = lib.types.bool;
          default = true;
        };
      };
    };

  mkOrgType = _:
    lib.types.submodule {
      options = {
        break_types = lib.mkOption {
          description = "List of break types (e.g., \"Time-Off\")";
          type = lib.types.listOf lib.types.str;
          default = ["Time-Off"];
        };

        checkin_task = lib.mkOption {
          description = "Default check-in task text when no active task";
          type = lib.types.str;
          default = "No active task";
        };

        exports_dir = lib.mkOption {
          description = "Directory for org exports";
          type = lib.types.str;
          default = "";
        };

        exports = lib.mkOption {
          description = "Export configurations (key-value pairs of export handlers)";
          type = lib.types.attrs;
          default = {};
        };

        autocheck = lib.mkOption {
          default = null;
          description = "Auto-check configuration";

          type = lib.types.nullOr (lib.types.submodule {
            options = {
              reminder = lib.mkOption {
                description = "Reminder time before autocheck in/out";
                default = 5;
                type = lib.types.nullOr lib.types.int;
              };

              "in" = lib.mkOption {
                default = "09:00";
                description = "Auto check-in time";
                type = lib.types.nullOr lib.types.str;
              };

              out = lib.mkOption {
                default = "17:00";
                description = "Auto check-out time";
                type = lib.types.nullOr lib.types.str;
              };
            };
          });
        };
      };
    };

  mkLayoutOption = _:
    lib.types.nullOr (lib.types.submodule {
      options = {
        name = mkNameOption {description = "Layout name";};
        cwd = mkCwdOption {};
        lazy = mkBoolOption {
          description = "Lazy load workspace";
          default = false;
        };
        opts = lib.mkOption {
          description = "Layout specific options.";
          type = lib.types.attrs;
          default = {};
        };
      };
    });

  # Templates

  tabTemplates = {
    editor = {
      name ? "editor",
      lazy ? false,
      ...
    }: {
      inherit name lazy;
      pane = {
        inherit name;
        cmd = ":nvim";
      };
    };

    term = {
      name ? "term",
      lazy ? true,
      ...
    }: {
      inherit name lazy;
      pane = {inherit name;};
    };

    blank = {
      name ? "tab",
      lazy ? true,
      ...
    }: {
      inherit name lazy;
      pane = {inherit name;};
    };

    vsplit = {
      name ? "vsplit",
      lazy ? true,
      left ? {},
      right ? {},
      ...
    }: {
      inherit name lazy;
      pane = {
        name = left.name or "left";
        right = {name = right.name or "right";};
      };
    };

    hsplit = {
      name ? "hsplit",
      lazy ? true,
      top ? {},
      bottom ? {},
      ...
    }: {
      inherit name lazy;
      pane = {
        name = top.name or "top";
        bottom = {name = bottom.name or "bottom";};
      };
    };

    grid = {
      name ? "grid",
      lazy ? true,
      top_left ? {},
      top_right ? {},
      bottom_left ? {},
      bottom_right ? {},
      ...
    }: {
      inherit name lazy;
      pane = {
        name = top_left.name or "top left";
        first_split = "right";
        right = {
          name = top_right.name or "top right";
          bottom = {name = bottom_right.name or "bottom right";};
        };
        bottom = {name = bottom_left.name or "bottom left";};
      };
    };
  };

  mkWorkspaceLayout = type: opts: workspaceTemplates.${type} opts;

  workspaceTemplates = {
    blank = opts: let
      name = opts.name or "Blank";
    in
      {
        inherit name;
        tabs = [
          {
            inherit name;
            pane = {inherit name;};
          }
        ];
      }
      // builtins.removeAttrs opts ["name" "tabs"];

    dev = opts: let
      inherit (builtins) isString removeAttrs;
      resolveTab = tab:
        if isString tab
        then tabTemplates.${tab} {name = tab;}
        else tabTemplates.${tab.type} (removeAttrs tab ["type"]);
      tabsSpec = opts.tabs or ["editor" "term" "vsplit" "hsplit" "grid"];
      name = opts.name or "DEV";
    in
      {
        inherit name;
        tabs = map resolveTab tabsSpec;
      }
      // removeAttrs opts ["name" "tabs"];
  };

  # Spec resolution

  resolveWorkspace = w: (
    if w.layout != null && w.layout.name or "" != ""
    then
      ((builtins.removeAttrs w ["layout"])
        // (mkWorkspaceLayout w.layout.name (w.layout.opts or {})))
    else builtins.removeAttrs w ["layout"]
  );

  resolveDomain = domain:
    domain
    // {
      workspaces = map resolveWorkspace domain.workspaces;
    };

  mkDefaultSpecs = layout: {
    local = {
      name = "local";
      workspaces = [
        {
          name = "Home";
          layout = {
            name = layout;
            opts = {
              name = "Home";
            };
          };
        }
      ];
    };
  };

  mkSpecOption = {layout ? "blank"}:
    lib.mkOption {
      description = "Vnix Specifications";
      type = lib.types.submodule {
        options = {
          domains = lib.mkOption {
            description = "Domains definition";
            type = lib.types.attrsOf (mkDomainType {});
            default = mkDefaultSpecs layout;
          };
        };
      };
    };
in {
  # Types

  inherit
    mkNameOption
    mkCwdOption
    mkBoolOption
    mkSizeOption
    mkPaneType
    mkTabType
    mkWorkspaceType
    mkDomainType
    mkOrgType
    mkLayoutOption
    ;

  # Templates

  inherit mkWorkspaceLayout;

  # Spec helpers

  inherit resolveWorkspace resolveDomain mkDefaultSpecs mkSpecOption;
}

{
  pkgs,
  inputs,
  config,
  lib,
  ...
}:
let
  wp = config.theme.wallpaper;
  hyprctl = "${inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/hyprctl";

  # wallpaper-set [next|current] [dark|light]
  # Shows wallpaper <index> in the given mode (default: from the freedesktop
  # color-scheme, which darkman sets). The index persists across logins.
  wallpaper-set = pkgs.writeShellScriptBin "wallpaper-set" ''
    state="''${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper-index"
    idx="$(cat "$state" 2>/dev/null || echo 0)"
    case "$idx" in ''' | *[!0-9]*) idx=0 ;; esac
    idx=$((idx % ${toString wp.count}))
    if [ "''${1:-current}" = next ]; then
      idx=$(((idx + 1) % ${toString wp.count}))
    fi

    mode="''${2:-}"
    if [ -z "$mode" ]; then
      case "$(${lib.getExe pkgs.dconf} read /org/gnome/desktop/interface/color-scheme 2>/dev/null)" in
        *light*) mode=light ;;
        *) mode=dark ;;
      esac
    fi

    mkdir -p "$(dirname "$state")"
    echo "$idx" > "$state"
    "${hyprctl}" hyprpaper wallpaper ", ${wp.dir}/$idx-$mode.jpg" || exit 0
    "${hyprctl}" hyprpaper unload unused >/dev/null 2>&1 || true
  '';
in
{
  services.hyprpaper = {
    enable = true;
    # nixpkgs build comes from cache.nixos.org; the flake build isn't cached anywhere
    package = pkgs.hyprpaper;

    importantPrefixes = [ "monitor" ];

    settings = {
      splash = false;

      wallpaper = [
        {
          monitor = "";
          path = "${config.theme.wallpaper.dark}";
          fit_mode = "cover";
        }
      ];
    };
  };

  home.packages = [ wallpaper-set ];

  # darkman -> hyprpaper: swap the current wallpaper to the new mode's variant.
  # Pass the mode explicitly: darkman's dconf script may not have run yet.
  services.darkman.scripts.wallpaper = ''
    ${lib.getExe wallpaper-set} current "$1"
  '';

  # Rotate through every wallpaper in the zip, one step per interval.
  systemd.user.services.wallpaper-rotate = {
    Unit = {
      Description = "Rotate to the next wallpaper";
      After = [ "hyprpaper.service" ];
      Requisite = [ "hyprpaper.service" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${lib.getExe wallpaper-set} next";
    };
  };

  systemd.user.timers.wallpaper-rotate = {
    Unit = {
      Description = "Rotate the wallpaper every 30 minutes";
      PartOf = [ "graphical-session.target" ];
    };
    Timer = {
      OnActiveSec = "30min";
      OnUnitActiveSec = "30min";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

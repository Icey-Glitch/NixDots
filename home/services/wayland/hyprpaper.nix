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

  # wallpaper-set [next|random|current] [dark|light]
  # Shows wallpaper <index> in the given mode (default: from the freedesktop
  # color-scheme, which darkman sets). `random` picks a different photo than
  # the current one. The index persists across logins.
  wallpaper-set = pkgs.writeShellScriptBin "wallpaper-set" ''
    state="''${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper-index"
    idx="$(cat "$state" 2>/dev/null || echo 0)"
    case "$idx" in ''' | *[!0-9]*) idx=0 ;; esac
    idx=$((idx % ${toString wp.count}))
    case "''${1:-current}" in
      next) idx=$(((idx + 1) % ${toString wp.count})) ;;
      random)
        # offset 1..count-1 so the photo always changes
        if [ ${toString wp.count} -gt 1 ]; then
          idx=$(((idx + 1 + RANDOM % (${toString wp.count} - 1)) % ${toString wp.count}))
        fi
        ;;
    esac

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

  # Hyprland's event socket -> wallpaper-set: a random photo on every
  # workspace switch (the `workspace>>` event; moving focus to the other
  # monitor sends only `focusedmon>>`, so it doesn't change the wallpaper).
  systemd.user.services.wallpaper-on-workspace = {
    # Started by hyprpaper, not graphical-session.target: hyprpaper is
    # ordered after that target, and a target is ordered after what it
    # wants, so WantedBy=graphical-session.target formed a cycle and systemd
    # dropped this unit at login.
    Unit = {
      Description = "Change the wallpaper on every workspace switch";
      After = [ "hyprpaper.service" ];
      PartOf = [ "hyprpaper.service" ];
    };
    Service = {
      ExecStart = lib.getExe (
        pkgs.writeShellScriptBin "wallpaper-on-workspace" ''
          sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
          ${lib.getExe pkgs.socat} -U - "UNIX-CONNECT:$sock" | while IFS= read -r line; do
            case "$line" in
              'workspace>>'*) ${lib.getExe wallpaper-set} random ;;
            esac
          done
        ''
      );
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "hyprpaper.service" ];
  };
}

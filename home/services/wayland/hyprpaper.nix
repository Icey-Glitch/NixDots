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
    state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}"
    state="$state_dir/wallpaper-index"
    mode_state="$state_dir/wallpaper-mode"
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

    mkdir -p "$state_dir"
    printf '%s\n' "$idx" > "$state"
    printf '%s\n' "$mode" > "$mode_state"
    "${hyprctl}" hyprpaper wallpaper ", ${wp.dir}/$idx-$mode.jpg" || exit 0
    # Keep same-mode wallpapers cached in hyprpaper across workspace switches;
    # only evict unused textures when explicitly switching dark/light mode.
    if [ -n "''${2:-}" ]; then
      "${hyprctl}" hyprpaper unload unused >/dev/null 2>&1 || true
    fi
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
          state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}"
          state="$state_dir/wallpaper-index"
          mode_state="$state_dir/wallpaper-mode"
          sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"

          read_mode() {
            mode=""
            if [ -r "$mode_state" ]; then
              IFS= read -r mode < "$mode_state" || mode=""
            fi
            case "$mode" in
              dark|light) ;;
              *)
                case "$(${lib.getExe pkgs.dconf} read /org/gnome/desktop/interface/color-scheme 2>/dev/null)" in
                  *light*) mode=light ;;
                  *) mode=dark ;;
                esac
                mkdir -p "$state_dir"
                printf '%s\n' "$mode" > "$mode_state"
                ;;
            esac
          }

          apply_random() {
            local idx=0
            [ -r "$state" ] && IFS= read -r idx < "$state" || true
            case "$idx" in ''' | *[!0-9]*) idx=0 ;; esac
            idx=$((idx % ${toString wp.count}))
            if [ ${toString wp.count} -gt 1 ]; then
              idx=$(((idx + 1 + RANDOM % (${toString wp.count} - 1)) % ${toString wp.count}))
            fi
            read_mode
            mkdir -p "$state_dir"
            printf '%s\n' "$idx" > "$state"
            "${hyprctl}" hyprpaper wallpaper ", ${wp.dir}/$idx-$mode.jpg" >/dev/null 2>&1 || true
          }

          pending=0
          due_ms=0
          exec 3< <(${lib.getExe pkgs.socat} -U - "UNIX-CONNECT:$sock")
          while true; do
            if [ "$pending" -eq 1 ]; then
              now_ms=$((10#''${EPOCHREALTIME/./} / 1000))
              rem_ms=$((due_ms - now_ms))
              if [ "$rem_ms" -le 0 ]; then
                pending=0
                apply_random
                continue
              fi
              printf -v timeout "0.%03d" "$rem_ms"
              if IFS= read -r -u 3 -t "$timeout" line; then
                case "$line" in
                  'workspace>>'*)
                    now_ms=$((10#''${EPOCHREALTIME/./} / 1000))
                    due_ms=$((now_ms + 100))
                    ;;
                esac
              else
                rc=$?
                if [ "$rc" -le 128 ]; then
                  break
                fi
                pending=0
                apply_random
              fi
            else
              IFS= read -r -u 3 line || break
              case "$line" in
                'workspace>>'*)
                  pending=1
                  now_ms=$((10#''${EPOCHREALTIME/./} / 1000))
                  due_ms=$((now_ms + 100))
                  ;;
              esac
            fi
          done
        ''
      );
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "hyprpaper.service" ];
  };
}

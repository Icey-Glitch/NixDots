{
  pkgs,
  inputs,
  config,
  lib,
  ...
}:
let
  wp = config.theme.wallpaper;
  superbg = inputs.superbg.packages.${pkgs.stdenv.hostPlatform.system}.default;

  wallpaper-set = pkgs.writeShellScriptBin "wallpaper-set" ''
    case "''${1:-current}" in
      next) ${lib.getExe superbg} next ;;
      random) ${lib.getExe superbg} random ;;
      current)
        if [ -n "''${2:-}" ]; then
          if ! ${lib.getExe superbg} mode "$2" >/dev/null 2>&1; then
            state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}"
            mkdir -p "$state_dir"
            printf '%s\n' "$2" > "$state_dir/wallpaper-mode"
          fi
        fi
        ;;
    esac
  '';
in
{
  home.packages = [
    superbg
    wallpaper-set
  ];

  services.darkman.scripts.wallpaper = ''
    ${lib.getExe wallpaper-set} current "$1"
  '';

  systemd.user.services.superbg = {
    Unit = {
      Description = "GPU-composited wallpaper daemon";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe superbg} daemon --dir ${wp.dir} --hyprland";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}

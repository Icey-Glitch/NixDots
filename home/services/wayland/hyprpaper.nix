{
  pkgs,
  inputs,
  config,
  ...
}:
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

  # darkman -> hyprpaper: swap to the mode's wallpaper variant live
  services.darkman.scripts.wallpaper =
    let
      hyprctl = "${inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/hyprctl";
    in
    ''
      if [ "$1" = "light" ]; then
        wp="${config.theme.wallpaper.light}"
      else
        wp="${config.theme.wallpaper.dark}"
      fi
      ${hyprctl} hyprpaper wallpaper ", $wp" || true
    '';
}

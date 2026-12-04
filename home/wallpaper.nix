{
  self,
  lib,
  ...
}:
let
  wallpapers = self.packages.x86_64-linux.wallpapers;
in
{
  options.theme.wallpaper = {
    dark = lib.mkOption {
      type = lib.types.str;
      description = "Wallpaper used in dark mode (default).";
    };
    light = lib.mkOption {
      type = lib.types.str;
      description = "Wallpaper used in light mode.";
    };
    dir = lib.mkOption {
      type = lib.types.str;
      description = "Directory holding <n>-dark.jpg and <n>-light.jpg for every rotation wallpaper.";
    };
    count = lib.mkOption {
      type = lib.types.ints.positive;
      description = "Number of wallpapers in the rotation.";
    };
  };

  config.theme.wallpaper = {
    dark = "${wallpapers}/dark.jpg";
    light = "${wallpapers}/light.jpg";
    dir = "${wallpapers}";
    inherit (wallpapers) count;
  };
}

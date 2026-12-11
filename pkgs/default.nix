{ inputs, self, ... }:
{
  systems = [ "x86_64-linux" ];

  perSystem =
    { pkgs, system, ... }:
    {
      _module.args.pkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };

      packages = {
        # instant repl with automatic flake loading
        repl = pkgs.callPackage ./repl { };

        # <n>-dark.jpg + <n>-light.jpg per photo: darker/lighter variants via a
        # gamma curve (pow >1 darkens, <1 lightens; 0 and 1 stay put, unlike
        # -modulate/-brightness-contrast, which clipped both ends); -resize scales
        # down (no crop, preserving aspect) so hyprpaper's `cover` fits each
        # monitor. dark.jpg/light.jpg are photo 0, for hyprlock and startup.
        wallpapers =
          let
            # Kept out of the repo in an encrypted zip in R2; Nix can't prompt
            # for its password, so pkgs/wallpaper/wallpaper.sh fetch decrypts
            # the photos into the store once per machine and this requires them.
            sources = map (
              f:
              pkgs.requireFile {
                inherit (f) name hash;
                message = ''
                  The wallpapers are not in the Nix store yet. Run this and enter
                  the zip password:

                    ./pkgs/wallpaper/wallpaper.sh fetch
                '';
              }
            ) (builtins.fromJSON (builtins.readFile ./wallpaper/wallpaper.json)).files;
          in
          pkgs.runCommand "wallpapers"
            {
              nativeBuildInputs = [ pkgs.imagemagick ];
              passthru.count = builtins.length sources;
            }
            ''
              mkdir -p $out
              i=0
              for src in ${pkgs.lib.concatStringsSep " " sources}; do
                # resize in linear light, then a gamma curve: it moves the
                # midtones but pins black and white, so nothing clips or crushes
                magick "$src" -colorspace RGB -resize 2560x -colorspace sRGB \
                  -evaluate pow 1.25 -strip -quality 95 $out/$i-dark.jpg
                magick "$src" -colorspace RGB -resize 2560x -colorspace sRGB \
                  -evaluate pow 0.8 -strip -quality 95 $out/$i-light.jpg
                i=$((i + 1))
              done
              ln -s 0-dark.jpg $out/dark.jpg
              ln -s 0-light.jpg $out/light.jpg
            '';

        bibata-hyprcursor = pkgs.callPackage ./bibata-hyprcursor { };

        stremio-linux-shell = pkgs.callPackage ./stremio-linux-shell {
          src = inputs.stremio;
          version = pkgs.lib.removePrefix "v" inputs._meta.stremio.tag;
        };
        wl-ocr = pkgs.callPackage ./wl-ocr { };

        # Discord Phoenix + Sunbird's loader, both pinned (see pkgs/sunbird)
        sunbird = pkgs.callPackage ./sunbird {
          loaderSo = inputs.sunbird;
          version = pkgs.lib.removePrefix "v" inputs._meta.sunbird.tag;
        };
      };
    };
}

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

        # <n>-dark.jpg + <n>-light.jpg per photo: brightness/contrast-adjusted
        # variants. -modulate is brightness,saturation,hue (%); -resize scales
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
                magick "$src" -modulate 65 -resize 2560x -strip $out/$i-dark.jpg
                magick "$src" -modulate 128 -brightness-contrast 0x-8 -resize 2560x -strip $out/$i-light.jpg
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
      };
    };
}

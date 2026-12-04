{
  pkgs,
  inputs,
  ...
}:
# games
{
  programs.mangohud.enable = true;
  home.packages = with pkgs; [
    # Default latency sometimes crackles
    (inputs.nix-gaming.packages.${pkgs.stdenv.hostPlatform.system}.osu-lazer-bin.override {
      pipewire_latency = "128/48000";
    })
    # nix-gaming's BakkesMod icon URL (bp-prod.nyc3.digitaloceanspaces.com) is
    # gone (404) and no cache has it, so fetch the BakkesMod org avatar instead.
    (inputs.nix-gaming.packages.${pkgs.stdenv.hostPlatform.system}.rocket-league.override {
      fetchurl =
        args:
        if (args.name or "") == "bakkesmod.png" then
          pkgs.fetchurl {
            name = "bakkesmod.png";
            url = "https://avatars.githubusercontent.com/u/50459282?v=4&s=256";
            hash = "sha256-LtCq5JuarIrpY2qLLwT3l9GVu9ReJ3RwFKg2Ruf6UMo=";
          }
        else
          pkgs.fetchurl args;
    })
    gamescope
    prismlauncher
    tetrio-desktop
    mgba
    (lutris.override { extraPkgs = p: [ p.libnghttp2 ]; })
    winetricks
  ];
}

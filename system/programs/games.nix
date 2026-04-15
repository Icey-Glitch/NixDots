{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    #inputs.slippi.nixosModules.default
  ];
  programs = {
    gamescope = {
      enable = true;
      enableWsi = true;
      capSysNice = true;
      args = [
        "--rt"
        "--expose-wayland"
      ];
    };

    steam = {
      enable = true;

      extraCompatPackages = [
        pkgs.proton-ge-bin
      ];

      # configured above
      gamescopeSession.enable = true;
    };

    nix-ld = {
      enable = true;
      libraries = pkgs.steam-run.args.multiPkgs pkgs;
    };
  };
}

{
  pkgs,
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.nixcord.homeModules.nixcord
  ];
  home.packages = [
    # inputs.arrpc.packages.${pkgs.system}.arrpc # disabled with services.arrpc below
    # Discord Phoenix (native client, alpha) with Sunbird's plugins
    # (Vesktop below is disabled for now; flip both enables and the arrpc line to bring it back)
    self.packages.${pkgs.stdenv.hostPlatform.system}.sunbird
  ];

  programs.nixcord = {
    enable = false; # Vesktop, disabled for now
    vesktop.enable = true;
    config = {
      themeLinks = [
        "https://raw.githubusercontent.com/LuckFire/amoled-cord/main/clients/amoled-cord.theme.css"
      ];
      plugins = {
        fakeNitro.enable = true;
        fixImagesQuality.enable = true;
        messageLogger.enable = true;
        validUser.enable = true;
        volumeBooster.enable = true;
      };
    };
  };

  # arRPC (Discord rich presence for Vesktop), disabled along with it
  services.arrpc.enable = false;
}

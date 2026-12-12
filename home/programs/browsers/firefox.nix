{
  pkgs,
  lib,
  config,
  inputs,
  self,
  ...
}:
{
  imports = [
    self.modules.cfirefox
    inputs.betterfox.modules.homeManager.betterfox
  ];

  #home.sessionVariables.DEFAULT_BROWSER = "${Firefox-custom}/bin/firefox";

  programs.firefox = {
    enable = true;
    #package = pkgs.librewolf;

    # Peskyfox (UI declutter) + Securefox (privacy/telemetry). Fastfox was
    # retired upstream in Betterfox 148.
    betterfox = {
      enable = true;
      profiles.betterfox.settings = {
        peskyfox = {
          enable = true;
          mozilla-ui.enable = false;
        };
        securefox.enable = true;
      };
    };
    policies =
      let
        Lists = [
          "https://big.oisd.nl/"
          "https://sbc.io/hosts/hosts"
          "https://github.com/DandelionSprout/adfilt/raw/master/LegitimateURLShortener.txt"
          "https://gist.githubusercontent.com/Icey-Glitch/d7e365b793bfae21759b750e316d3744/raw/63a1661f3c7e0aac85a8fbb9499fa305d4507e91/ytbetter.txt"
        ];
      in
      {
        "3rdparty".Extensions = {
          # https://github.com/gorhill/uBlock/blob/master/platform/common/managed_storage.json
          "uBlock0@raymondhill.net".adminSettings = {
            userSettings = {
              uiTheme = "dark";
              uiAccentCustom = true;
              cloudStorageEnabled = lib.mkForce false; # Security liability?
              importedLists = Lists;
              externalLists = lib.concatStringsSep "\n" Lists;
            };
            selectedFilterLists = Lists ++ [
              "adguard-generic"
              "adguard-annoyance"
              "adguard-social"
              "adguard-spyware-url"
              "easylist"
              "easyprivacy"
              "plowe-0"
              "ublock-abuse"
              "ublock-badware"
              "ublock-filters"
              "ublock-privacy"
              "ublock-quick-fixes"
              "ublock-unbreak"
              "urlhaus-1"
            ];
          };
        };
      };

    profiles = {
      betterfox = {
        isDefault = true;
        extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
          ublock-origin
          sponsorblock
          clearurls
          old-reddit-redirect
          youtube-redux
          return-youtube-dislikes
          reddit-enhancement-suite
          darkreader
          fastforwardteam
          violentmonkey
        ];

        settings = config.cfirefox.settings;
      }
      // {
        extraConfig = builtins.concatStringsSep "\n" [
          config.cfirefox.extraConfig
          ''

            /* Custom User.js */
            user_pref("browser.tabs.firefox-view-next", false);
            user_pref("privacy.sanitize.sanitizeOnShutdown", false);
            user_pref("privacy.clearOnShutdown.cache", false);
            user_pref("privacy.clearOnShutdown.cookies", false);
            user_pref("privacy.clearOnShutdown.offlineApps", false);
            user_pref("browser.sessionstore.privacy_level", 0);
            user_pref("browser.newtabpage.activity-stream.system.showWeather", false);

            // blank page on startup (was set by arkenfox 0103)
            user_pref("browser.startup.homepage", "chrome://browser/content/blanktab.html");

            // Firefox Accounts off; this alone disables Sync and its UI
            user_pref("identity.fxaccounts.enabled", false);


          ''
        ];
      };
      # test = {
      #   id = 1;
      #  betterfox = {
      #   enable = true;
      #};
      #name = "test";
      #betterfox = {
      #"FASTFOX".enable = true;
      #"smoothfox".enable = true;
      #};
      #};
    };
  };
}

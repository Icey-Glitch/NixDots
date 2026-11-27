{ pkgs, ... }:
{
  imports = [
    ./betterbird.nix
    ./zathura
    ./vscodium.nix
    ./obs.nix
    ./webcord.nix
  ];

  home.packages = with pkgs; [
    # iaito # broken in nixpkgs 2026-11: Qt 6.12 uic rejects AddressableItemList<> in .ui files
    maestral
    keepassxc
    # iaito # broken in nixpkgs 2026-11: Qt 6.12 uic rejects AddressableItemList<> in .ui files
    cups
    #ansel
    hunspell
    #element-desktop
    hunspellDicts.en_US-large
    qbittorrent
    libreoffice
    obsidian
    xournalpp
  ];
}

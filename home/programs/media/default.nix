{ pkgs, self, ... }:
# media - control and enjoy audio/video
{
  imports = [
    ./mpv.nix
  ];

  home.packages = with pkgs; [
    # audio control
    pulsemixer
    pwvucontrol
    crosspipe

    # audio
    tauon
    amberol
    spotify
    nicotine-plus

    # Stremio (dropped: built from source)
    # stremio
    syncplay
    supersonic

    # Twitch
    # streamlink-twitch-gui-bin removed from nixpkgs 2026-09-02 (insecure electron)
    chatterino2

    # images
    loupe

    # videos
    celluloid

    # torrents
    transmission_4-gtk
  ];
}

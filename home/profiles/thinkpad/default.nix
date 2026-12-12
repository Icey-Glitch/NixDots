{ lib, ... }:
{
  imports = [
    # editors
    ../../editors/helix
    # ../../editors/neovim

    # programs
    ../../programs
    ../../programs/games
    ../../programs/wayland
    ../../programs/rdp.nix
    ../../programs/librepods.nix
    ../../services/quickshell

    # services
    ../../services/system/yubikey-gpg.nix
    ../../services/media/easyeffects

    # system services
    ../../services/system/polkit-agent.nix
    ../../services/system/udiskie.nix

    # wayland-specific
    ../../services/wayland/superbg.nix
    ../../services/wayland/hypridle.nix

    # terminal emulators
    ../../terminal/emulators/foot.nix
  ];

  services.easyeffects = {
    # 10-band IIR EQ avoids FIR convolution & kernel resampling overhead on battery.
    useConvolver = false;
    settings = {
      EffectsPipelines = {
        inactivityTimeout = 5;
        enableLevelMetersAnimation = false;
        levelMetersFpsCap = 15;
      };
      Spectrum.state = false;
    };
  };

  wayland.windowManager.hyprland.settings = {
    misc = {
      vrr = lib.mkForce 2;
    };
    monitor = [
      "eDP-1, 1920x1080@60.02, 0x0, 1.5"
    ];
    decoration = {
      blur.enabled = lib.mkForce false;
      shadow.enabled = lib.mkForce false;
    };
  };
  cfirefox.extraConfig = ''
    user_pref("layout.css.devPixelsPerPx", "1.5");
    // UHD 620 (Kaby Lake-R) decodes H.264/HEVC/VP8/VP9 in hardware but not
    // AV1; with AV1 off, YouTube & co. serve VP9 instead of software dav1d.
    user_pref("media.av1.enabled", false);
  '';
}

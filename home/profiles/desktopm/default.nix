{
  config,
  lib,
  self,
  ...
}:
{
  imports = [
    # editors
    ../../editors/helix
    # ../../editors/neovim

    # programs
    ../../programs
    ../../programs/games
    #../../programs/games/slippi.nix
    ../../programs/wayland
    ../../services/quickshell

    # services
    ../../services/system/yubikey-gpg.nix
    ../../services/media/easyeffects

    # system services
    ../../services/system/polkit-agent.nix
    ../../services/system/udiskie.nix

    # wayland-specific
    #    ../../services/wayland/gammastep.nix
    ../../services/wayland/hyprpaper.nix
    ../../services/wayland/hypridle.nix

    # terminal emulators
    ../../terminal/emulators/foot.nix
  ];

  # quickshell (bar, notifications, sidebar, OSD) reads its QML straight from
  # the repo checkout, so edits apply on restart without a rebuild. Forced over
  # home/services/quickshell, which copies the QML into the store instead.
  xdg.configFile."quickshell".source = lib.mkForce (
    config.lib.file.mkOutOfStoreSymlink "/home/icey/Git/newdots/NixDots/home/services/quickshell"
  );

  # Put the bar, sidebar and OSD on the Dell (utils/Config.qml).
  systemd.user.sessionVariables.QS_MONITOR = "HDMI-A-1";

  wayland.windowManager.hyprland.settings = {
    cursor = {
      no_hardware_cursors = true;
    };
    monitor = [
      "DP-2, preferred, auto-left, 1, transform, 1, vrr, 0"
      "DP-1, 1920x1080@240, auto-right, 1, vrr, 2"
    ];

    "monitorv2[desc:Dell Inc. AW2725D CC19584]" = {
      mode = "2560x1440@280";
      position = "0x0";
      scale = 1;
      bitdepth = 10;
      # cm = "auto";
      # supports_wide_color = 1;
      vrr = 0;
    };
  };

  cfirefox.extraConfig = ''
    user_pref("media.ffmpeg.vaapi.enabled", false);
    user_pref("media.ffvpx.enabled", false);
    user_pref("media.rdd-ffmpeg.enabled", false);
    user_pref("media.av1.enabled", true);
    user_pref("gfx.webrender.all", true);
    user_pref("layers.gpu-process.enabled", true);
    user_pref("widget.wayland.opaque-region.enabled", false);
    user_pref("gfx.x11-egl.force-enabled", true);
    user_pref("widget.dmabuf.force-enabled", true);
    user_pref("media.hardware-video-decoding.force-enabled", true);
  '';
}

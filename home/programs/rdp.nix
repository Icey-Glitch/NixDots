{ pkgs, ... }:
let
  # FreeRDP with H.264 (RDP GFX AVC420/AVC444) decoded on the GPU via VA-API.
  #
  # nixpkgs builds FreeRDP with OpenH264, a software decoder. FreeRDP tries
  # OpenH264 before FFmpeg (libfreerdp/codec/h264.c), so it has to go for
  # FFmpeg's decoder to be used at all; WITH_FFMPEG_HWACCEL (the 3.x
  # replacement for the deprecated WITH_VAAPI) makes FFmpeg open a VA-API
  # device, /dev/dri/renderD128 by default (override: FREERDP_HWCTX_DEVICE).
  # If VA-API fails it falls back to FFmpeg's software decoder.
  freerdp = pkgs.freerdp.overrideAttrs (old: {
    cmakeFlags = old.cmakeFlags ++ [
      (pkgs.lib.cmakeBool "WITH_OPENH264" false)
      (pkgs.lib.cmakeBool "WITH_FFMPEG_HWACCEL" true)
    ];
  });

  # Remmina's RDP plugin links libfreerdp, but FreeRDP only asks for hardware
  # H.264 when FreeRDP_SoftwareGdi is off (libfreerdp/gdi/gfx.c), and Remmina
  # hard-codes it on; it also only hooks up the GFX pipeline in that mode.
  # Do what FreeRDP's own clients do with /gdi:hw (client/common/client.c):
  # software framebuffer, GFX pipeline always on, H.264 decoded via VA-API.
  # In libfreerdp the setting only gates hardware decoding (GFX H.264 and the
  # video channel); the rest of its uses are in FreeRDP's X11/Windows clients.
  remmina = (pkgs.remmina.override { inherit freerdp; }).overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace plugins/rdp/rdp_plugin.c --replace-fail \
        'FreeRDP_SoftwareGdi, TRUE);' 'FreeRDP_SoftwareGdi, FALSE);'
      # connect + disconnect handlers: the GFX pipeline no longer depends on it
      substituteInPlace plugins/rdp/rdp_channels.c \
        --replace-fail 'if (freerdp_settings_get_bool(rfi->clientContext.context.settings, FreeRDP_SoftwareGdi)) {' 'if (TRUE) {' \
        --replace-fail 'if (freerdp_settings_get_bool(rfi->clientContext.context.settings, FreeRDP_SoftwareGdi))' 'if (TRUE)'
    '';
  });
  # sdl-freerdp with the flags that give GPU-decoded H.264:
  #   /gfx:AVC444   offer GFX caps up to 10.7 so Windows picks H.264
  #                 (/gfx:AVC420 only offers the 8.x caps, and Windows then
  #                 sends ClearCodec + RemoteFX Progressive, all on the CPU)
  #   /gdi:hw       SoftwareGdi off: FreeRDP only uses VA-API in this mode
  #   /network:lan  report a LAN link so Windows doesn't lower the quality
  # SDL draws the framebuffer on the GPU, so this uses ~30% less CPU than
  # Remmina. Hotkeys: Right Shift + Enter (fullscreen), M (minimize),
  # D (disconnect). Extra arguments are passed through, e.g. `/f`.
  rdp-desktopwm = pkgs.writeShellScriptBin "rdp-desktopwm" ''
    exec ${freerdp}/bin/sdl-freerdp \
      /v:desktopwm.homelab /u:ice \
      /gfx:AVC444 /gdi:hw /network:lan \
      /dynamic-resolution /size:1600x900 \
      /cert:tofu \
      "$@"
  '';
in
{
  home.packages = [
    freerdp # sdl-freerdp (SDL3, native Wayland), xfreerdp
    remmina
    rdp-desktopwm
  ];

  xdg.desktopEntries.rdp-desktopwm = {
    name = "Desktop (desktopwm)";
    genericName = "Remote Desktop";
    comment = "RDP to desktopwm.homelab with GPU-decoded H.264";
    exec = "rdp-desktopwm";
    icon = "preferences-desktop-remote-desktop";
    terminal = false;
    categories = [
      "Network"
      "RemoteAccess"
    ];
  };
}

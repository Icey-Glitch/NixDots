{ pkgs, lib, ... }:
let
  # AirPods squeeze (keyd turns it into F24, see default.nix): pause + mute,
  # or unmute + resume when already muted. Decided from the mute state rather
  # than toggling both blindly, so pausing from an app can't leave the two
  # out of step.
  #
  # playerctl on its own targets whichever MPRIS player it finds first, often
  # a Firefox tab even while Spotify is playing, so the AirPods prefer
  # Spotify and fall back to any other player.
  playerctl = "${lib.getExe pkgs.playerctl} -p spotify,%any";
  airpods-squeeze = pkgs.writeShellScript "airpods-squeeze" ''
    wpctl=${lib.getExe' pkgs.wireplumber "wpctl"}
    if $wpctl get-volume @DEFAULT_AUDIO_SINK@ | ${lib.getExe pkgs.gnugrep} -q MUTED; then
      $wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
      ${playerctl} play
    else
      ${playerctl} pause
      $wpctl set-mute @DEFAULT_AUDIO_SINK@ 1
    fi
  '';
  # double squeeze, sent as F23 by keyd
  airpods-next = pkgs.writeShellScript "airpods-next" "${playerctl} next";
in
{
  # hyprland.lua does require("per_host"); every Hyprland host must provide it.
  environment.etc."xdg/hypr/per_host.lua".text = ''
    ---------------------------------
    ---- HOST-SPECIFIC (thinkpad) ---
    ---------------------------------

    hl.monitor({
      output   = "eDP-1",
      mode     = "1920x1080@60.02",
      position = "0x0",
      scale    = 1.5,
    })

    -- integrated graphics: skip the expensive effects
    hl.config({
      decoration = {
        blur = {
          enabled = false,
        },
        shadow = {
          enabled = false,
        },
      },
      -- SDR-only panels: Hyprland's colour management (on by default) remaps
      -- SDR content and shifts the colours, so leave the output untouched.
      render = {
        cm_enabled  = false,
        cm_auto_hdr = 0,
      },
    })

    -- AirPods squeeze, sent as F24 by keyd: pause + mute / unmute + resume
    hl.bind("F24", hl.dsp.exec_cmd("${airpods-squeeze}"), { locked = true, dont_inhibit = true })
    -- AirPods double squeeze, sent as F23 by keyd. By keycode: XKB turns F23
    -- into XF86TouchpadOff.
    hl.bind("code:201", hl.dsp.exec_cmd("${airpods-next}"), { locked = true, dont_inhibit = true })
  '';
}

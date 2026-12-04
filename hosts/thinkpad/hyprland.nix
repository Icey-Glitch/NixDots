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
    })
  '';
}

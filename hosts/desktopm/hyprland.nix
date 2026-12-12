{
  environment.etc."xdg/hypr/per_host.lua".text = ''
    -----------------------------------
    ---- HOST-SPECIFIC (desktopm) -----
    -----------------------------------

    hl.monitor({
      output    = "DP-2",
      mode      = "preferred",
      position  = "auto-left",
      scale     = 1,
      transform = 1,
      vrr       = 0,
    })

    hl.monitor({
      output   = "DP-1",
      mode     = "1920x1080@240",
      position = "auto-right",
      scale    = 1,
      vrr      = 2,
    })

    hl.monitor({
      output   = "desc:Dell Inc. AW2725D CC19584",
      mode     = "2560x1440@280",
      position = "0x0",
      scale    = 1,
      bitdepth = 10,
      vrr      = 0,
    })

    -------------------------------------------------------------
    ---- HDR (AW2725D), Windows "Use HDR"-style ----------------
    -------------------------------------------------------------
    -- The desktop stays in HDR (BT.2020 + PQ) all the time, like Windows with
    -- "Use HDR" on. HDR clients (mpv gpu-next, HDR games via wine-wayland,
    -- browsers with Wayland color management) pass through untouched; SDR
    -- windows are mapped into the HDR signal using the sdr_* values below.
    -- SUPER+ALT+B toggles HDR <-> SDR, mirroring Windows' Win+Alt+B. A config
    -- reload puts the monitor back in HDR.
    local HDR_OUTPUT = "desc:Dell Inc. AW2725D CC19584"

    local HDR_ON = {
      output = HDR_OUTPUT,
      cm = "hdr",
      -- How bright SDR white is, in nits: the equivalent of Windows'
      -- "SDR content brightness" slider. 80 (Hyprland's default) is very dim
      -- on an OLED; raise or lower to taste.
      sdr_max_luminance = 250,
      -- SDR black in nits. The 0.2 default lifts blacks; keep OLED black black.
      sdr_min_luminance = 0.005,
      -- Decode SDR with gamma 2.2, the way SDR monitors actually display it.
      -- Windows uses piecewise sRGB here, which is why SDR looks washed out
      -- in Windows HDR mode.
      sdr_eotf = "gamma22",
      sdrbrightness = 1.0,
      sdrsaturation = 1.0,
    }

    local HDR_OFF = {
      output = HDR_OUTPUT,
      cm = "srgb",
    }

    hl.monitor(HDR_ON)

    -- With HDR toggled off, still switch to HDR for fullscreen HDR content
    -- (this is Hyprland's default, set explicitly so it's visible).
    hl.config({
      render = {
        cm_auto_hdr = 1,
      },
    })

    -- HDR tone mapping: use the "limited" curve everywhere. The default curve
    -- is Reinhard-style and compresses the whole range, not just highlights:
    -- for a movie mastered at 4000 nits on this 1015-nit panel it puts
    -- 203-nit paper white at ~123 nits and 1000-nit highlights at ~348, so
    -- HDR video looks dim and flat. "limited" leaves everything below a
    -- ~500-nit knee untouched and only rolls off the highlights above it.
    -- Content that fits the panel (most games) isn't tone mapped either way.
    hl.window_rule({ match = { class = ".*" }, tonemap = "limited" })

    local hdr_enabled = true
    hl.bind(mod .. " + ALT + B", function()
      hdr_enabled = not hdr_enabled
      hl.monitor(hdr_enabled and HDR_ON or HDR_OFF)
      hl.notification.create({
        text = hdr_enabled and "HDR on" or "HDR off",
        duration = 2000,
      })
    end)

    -- The Dell (OLED) drops off HDMI entirely when it goes into standby after
    -- DPMS off, so on wake Hyprland sees a brand-new monitor and hyprpaper
    -- sometimes misses it, leaving no wallpaper. Restart hyprpaper whenever a
    -- monitor appears. try-restart is a no-op at login, before hyprpaper runs.
    hl.on("monitor.added", function()
      hl.exec_cmd("sleep 1; systemctl --user try-restart hyprpaper.service")
    end)
  '';
}

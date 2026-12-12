{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.services.pipewire.inputDenoising.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable PipeWire DeepFilterNet microphone noise-canceling filter chain.";
  };

  config = {
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      jack.enable = true;
      pulse.enable = true;

      wireplumber.extraConfig."wireplumber.profiles".main."monitor.libcamera" = "disabled";

      # Let the graph run at the source's rate instead of resampling everything
      # to 48 kHz (44.1 kHz music, hi-res files). PipeWire switches rate when the
      # device is idle or only one rate is playing, and falls back to the nearest
      # rate the hardware supports.
      extraConfig.pipewire."10-clock-rates"."context.properties"."default.clock.allowed-rates" =
        lib.mkDefault
          [
            44100
            48000
            88200
            96000
            176400
            192000
          ];

      # Resampler quality for when resampling still happens (two rates at once,
      # the 48 kHz DeepFilter mic). Default is 4; 10 is cleaner and cheap.
      extraConfig.pipewire."10-resample-quality"."stream.properties"."resample.quality" =
        lib.mkDefault 10;
      extraConfig.pipewire-pulse."10-resample-quality"."stream.properties"."resample.quality" =
        lib.mkDefault 10;
      extraConfig.client."10-resample-quality"."stream.properties"."resample.quality" = lib.mkDefault 10;

      # Stolen from TLATER
      extraLadspaPackages = lib.mkIf config.services.pipewire.inputDenoising.enable [
        pkgs.deepfilternet
      ];
      extraConfig.pipewire."99-input-denoising" =
        lib.mkIf config.services.pipewire.inputDenoising.enable
          {
            "context.properties" = {
              "module.x11.bell" = false;
              "module.jackdbus-detect" = false;
            };

            "context.modules" = [
              {
                name = "libpipewire-module-filter-chain";
                args = {
                  "node.description" = "DeepFilter Noise Canceling source";
                  "media.name" = "DeepFilter Noise Canceling source";

                  "filter.graph" = {
                    nodes = [
                      {
                        type = "ladspa";
                        name = "DeepFilter Mono";
                        plugin = "libdeep_filter_ladspa";
                        label = "deep_filter_mono";
                        control = {
                          "Attenuation Limit (dB)" = 100;
                        };
                      }
                    ];
                  };

                  "audio.rate" = 48000;
                  "audio.position" = "[MONO]";

                  "capture.props"."node.passive" = true;
                  "playback.props"."media.class" = "Audio/Source";
                };
              }
            ];
          };
    };

    services.pulseaudio.enable = lib.mkForce false;
  };
}

# EasyEffects with AutoEq headphone correction presets.
#
# ./autoeq/*.txt are AutoEq "ParametricEQ.txt" files, copied verbatim from
# https://github.com/jaakkopasanen/AutoEq/tree/master/results (Harman target).
# Each one becomes an output preset of the same name. To add a headphone, find
# it at https://autoeq.app or in results/INDEX.md, drop its ParametricEQ.txt in
# ./autoeq/ named "<Headphone>.txt", and rebuild.
#
# If ./autoeq/<name>.wav (AutoEq's "minimum phase 48000Hz.wav") exists, the
# preset uses it in the Convolver instead of the 10-band EQ. Every preset ends
# with Loudness (equal-loudness compensation, see `loudness` below).
#
# Bands are built the way EasyEffects' own "Import APO" does it
# (src/equalizer_apo.cpp): APO (DR) band mode, preamp as the input gain.
#
# Vicinae: every preset gets an "EQ: <preset>" script command, plus
# "EQ: Toggle Bypass", "EQ: Current Preset", "EQ: Quieter" and "EQ: Louder".
# They talk to the running EasyEffects over its local socket ($XDG_RUNTIME_DIR/EasyEffectsServer).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  autoeqDir = ./autoeq;

  types = {
    PK = "Bell";
    LSC = "Lo-shelf";
    HSC = "Hi-shelf";
  };

  # "6.7" -> 6.7, "105" -> 105.0 (AutoEq numbers are plain decimals)
  toF = s: builtins.fromJSON (lib.removePrefix "+" s) + 0.0;

  num = "([-+]?[0-9]+(\\.[0-9]+)?)";

  parseFilter =
    line:
    let
      m = builtins.match "Filter [0-9]+: ON ([A-Z]+) Fc ${num} Hz Gain ${num} dB Q ${num}.*" line;
    in
    if m == null then
      null
    else
      {
        type = types.${builtins.elemAt m 0} or (throw "autoeq: unsupported filter type in: ${line}");
        frequency = toF (builtins.elemAt m 1);
        gain = toF (builtins.elemAt m 3);
        q = toF (builtins.elemAt m 5);
      };

  parse =
    file:
    let
      lines = lib.splitString "\n" (builtins.readFile file);
      preampLine = lib.findFirst (l: lib.hasPrefix "Preamp:" l) "Preamp: 0 dB" lines;
      preamp = toF (builtins.head (builtins.match "Preamp: ${num} dB.*" preampLine));
      filters = builtins.filter (f: f != null) (map parseFilter lines);
    in
    {
      inherit preamp filters;
    };

  mkChannel =
    filters:
    lib.listToAttrs (
      lib.imap0 (
        i: f:
        lib.nameValuePair "band${toString i}" {
          inherit (f)
            type
            frequency
            gain
            q
            ;
          mode = "APO (DR)";
          slope = "x1";
          solo = false;
          mute = false;
          width = 4.0;
        }
      ) filters
    );

  # 10-band parametric EQ from <name>.txt (fallback when there's no .wav).
  mkEqualizer =
    name:
    let
      eq = parse (autoeqDir + "/${name}.txt");
      channel = mkChannel eq.filters;
    in
    {
      bypass = false;
      input-gain = eq.preamp;
      output-gain = 0.0;
      mode = "IIR";
      split-channels = false;
      balance = 0.0;
      pitch-left = 0.0;
      pitch-right = 0.0;
      num-bands = builtins.length eq.filters;
      left = channel;
      right = channel;
    };

  # AutoEq's minimum-phase FIR (<name>.wav, installed as irs/<name>.irs): follows
  # the full correction curve instead of 10 bands, zero latency. AutoEq already
  # normalizes it to a -0.2 dB peak, so no input gain and no autogain.
  # EasyEffects resamples it when PipeWire runs at another rate.
  mkConvolver = name: {
    bypass = false;
    input-gain = 0.0;
    output-gain = 0.0;
    kernel-name = name;
    ir-width = 100;
    autogain = false;
    dry = -100.0;
    wet = 0.0;
    sofa = {
      azimuth = 0.0;
      elevation = 0.0;
      radius = 1.0;
    };
  };

  # Equal-loudness compensation (ISO 226:2023). Its `volume` is the listening
  # level: at 0 dB it does nothing; turned down it attenuates and restores the
  # bass/treble ears lose at low levels. Driven by "EQ: Quieter"/"EQ: Louder".
  # IIR mode so it adds no FFT latency (games).
  loudness = {
    bypass = false;
    input-gain = 0.0;
    output-gain = 0.0;
    mode = "IIR";
    fft = "4096";
    iir-approximation = "Normal";
    std = "ISO226-2023";
    volume = 0.0;
    clipping = false;
    clipping-range = 6.0;
  };

  hasFir =
    name: config.services.easyeffects.useConvolver && builtins.pathExists (autoeqDir + "/${name}.wav");

  mkPreset = name: {
    output = {
      blocklist = [ ];
      plugins_order = [
        (if hasFir name then "convolver#0" else "equalizer#0")
        "loudness#0"
      ];
      "loudness#0" = loudness;
    }
    // (
      if hasFir name then { "convolver#0" = mkConvolver name; } else { "equalizer#0" = mkEqualizer name; }
    );
  };

  files = lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".txt" n) (
    builtins.readDir autoeqDir
  );

  presetNames = map (lib.removeSuffix ".txt") (lib.attrNames files);

  # Sends one command to EasyEffects and prints its reply (if any).
  ee = pkgs.writeShellScript "ee-cmd" ''
    sock="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/EasyEffectsServer"
    if [ ! -S "$sock" ]; then
      echo "EasyEffects isn't running"
      exit 1
    fi
    printf '%s\n' "$1" | ${pkgs.socat}/bin/socat -t 1 - UNIX-CONNECT:"$sock"
  '';

  # Moves the Loudness level by $1 dB, kept within -60..0 dB.
  stepVolume = pkgs.writeShellScript "ee-loudness-step" ''
    cur=$(${ee} "get_property:output:loudness:0:volume") || exit 1
    case "$cur" in
      error*|"") echo "No Loudness in the current preset"; exit 1 ;;
    esac
    new=$(${pkgs.gawk}/bin/awk -v c="$cur" -v s="$1" 'BEGIN { v = c + s; if (v > 0) v = 0; if (v < -60) v = -60; printf "%d", v }')
    ${ee} "set_property:output:loudness:0:volume:$new" >/dev/null
    echo "Level $new dB"
  '';

  # A Vicinae (Raycast-compatible) script command.
  mkScript = title: body: {
    source = pkgs.writeShellScript "vicinae-${lib.toLower (lib.replaceStrings [ " " ] [ "-" ] title)}" ''
      # @raycast.schemaVersion 1
      # @raycast.title ${title}
      # @raycast.mode silent
      # @raycast.icon 🎧
      # @raycast.packageName EasyEffects
      ${body}
    '';
  };

  slug = name: lib.toLower (lib.replaceStrings [ " " "(" ")" ] [ "-" "" "" ] name);
in
{
  options.services.easyeffects.useConvolver = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Prefer AutoEq FIR convolver presets over 10-band IIR parametric EQ.";
  };

  config = {
    services.easyeffects = {
      enable = true;
      extraPresets = lib.genAttrs presetNames mkPreset;
      settings.EffectsPipelines = {
        # Output-only AutoEq presets; disabling input processing stops EasyEffects
        # from running ee_sie_* nodes and inserting itself before mic denoising.
        processAllInputs = lib.mkDefault false;
        excludeMonitorStreams = lib.mkDefault true;
        ignoreSystemNotifications = lib.mkDefault true;
        inactivityTimerEnable = lib.mkDefault true;
        inactivityTimeout = lib.mkDefault 10;
      };
    };

    xdg.dataFile =
      lib.listToAttrs (
        map (
          name: lib.nameValuePair "easyeffects/irs/${name}.irs" { source = autoeqDir + "/${name}.wav"; }
        ) (builtins.filter hasFir presetNames)
      )
      // lib.listToAttrs (
        map (
          name:
          lib.nameValuePair "vicinae/scripts/eq-${slug name}.sh" (
            mkScript "EQ: ${name}" ''
              ${ee} ${lib.escapeShellArg "load_preset:output:${name}"} >/dev/null || exit 1
              ${ee} "global_bypass:0" >/dev/null
              echo ${lib.escapeShellArg "EQ: ${name}"}
            ''
          )
        ) presetNames
      )
      // {
        "vicinae/scripts/eq-toggle-bypass.sh" = mkScript "EQ: Toggle Bypass" ''
          ${ee} "toggle_global_bypass" >/dev/null || exit 1
          if [ "$(${ee} get_global_bypass)" = 1 ]; then echo "EQ off (bypassed)"; else echo "EQ on"; fi
        '';
        "vicinae/scripts/eq-current-preset.sh" = mkScript "EQ: Current Preset" ''
          preset=$(${ee} "get_last_loaded_preset:output") || exit 1
          if [ "$(${ee} get_global_bypass)" = 1 ]; then state=" (bypassed)"; else state=""; fi
          vol=$(${ee} "get_property:output:loudness:0:volume")
          echo "EQ: ''${preset:-none}$state, level ''${vol%%.*} dB"
        '';
        "vicinae/scripts/eq-quieter.sh" = mkScript "EQ: Quieter" "${stepVolume} -5";
        "vicinae/scripts/eq-louder.sh" = mkScript "EQ: Louder" "${stepVolume} 5";
      };
  };
}

# EasyEffects with AutoEq headphone correction presets.
#
# ./autoeq/*.txt are AutoEq "ParametricEQ.txt" files, copied verbatim from
# https://github.com/jaakkopasanen/AutoEq/tree/master/results (Harman target).
# Each one becomes an output preset of the same name. To add a headphone, find
# it at https://autoeq.app or in results/INDEX.md, drop its ParametricEQ.txt in
# ./autoeq/ named "<Headphone>.txt", and rebuild.
#
# Bands are built the way EasyEffects' own "Import APO" does it
# (src/equalizer_apo.cpp): APO (DR) band mode, preamp as the input gain.
#
# Vicinae: every preset gets an "EQ: <preset>" script command, plus
# "EQ: Toggle Bypass" and "EQ: Current Preset". They talk to the running
# EasyEffects over its local socket ($XDG_RUNTIME_DIR/EasyEffectsServer).
{ lib, pkgs, ... }:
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

  mkPreset =
    file:
    let
      eq = parse file;
      channel = mkChannel eq.filters;
    in
    {
      output = {
        blocklist = [ ];
        plugins_order = [ "equalizer#0" ];
        "equalizer#0" = {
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
      };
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
  services.easyeffects = {
    enable = true;
    extraPresets = lib.listToAttrs (
      map (name: lib.nameValuePair name (mkPreset (autoeqDir + "/${name}.txt"))) presetNames
    );
  };

  xdg.dataFile =
    lib.listToAttrs (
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
        echo "EQ: ''${preset:-none}$state"
      '';
    };
}

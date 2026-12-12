# LibrePods: AirPods battery, noise control, ear detection and conversational
# awareness on Linux (https://github.com/librepods-org/librepods).
#
# nixpkgs packages v0.2.5; upstream's v1.x releases are Android-only, so that
# is the current Linux app. The system side lives in
# system/hardware/bluetooth.nix (WirePlumber's dummy AVRCP player).
#
# Hearing-aid features additionally need `DeviceID = bluetooth:004C:0000:0000`
# in BlueZ's main.conf. Upstream says to set it only while adjusting them,
# since AirPods may then disconnect, so it is not set here.
{
  config,
  pkgs,
  lib,
  ...
}:
let
  # Ear detection switches the AirPods' card profile to "off" when both buds
  # are out and back to A2DP when one goes in. The card name is looked up only
  # once, when the device connects (setConnectedDeviceMacAddress); if
  # PipeWire hasn't created the bluez card yet on a reconnect, it stays empty
  # and every later "in ear" fails with "output name is empty, cannot activate
  # A2DP profile", leaving the AirPods silent with their profile off. Look the
  # name up again before switching. (Compiles LibrePods itself; its deps are
  # cached.)
  librepods-fixed = pkgs.librepods.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace media/mediacontroller.cpp \
        --replace-fail \
          'void MediaController::activateA2dpProfile() {' \
          'void MediaController::activateA2dpProfile() {
        if (!connectedDeviceMacAddress.isEmpty() && m_deviceOutputName.isEmpty())
          m_deviceOutputName = getAudioDeviceName();' \
        --replace-fail \
          'void MediaController::removeAudioOutputDevice() {' \
          'void MediaController::removeAudioOutputDevice() {
        if (!connectedDeviceMacAddress.isEmpty() && m_deviceOutputName.isEmpty())
          m_deviceOutputName = getAudioDeviceName();'
    '';
  });

  # The session exports QT_STYLE_OVERRIDE=kvantum (home/programs/qt.nix). Qt 6
  # also takes it as the Qt Quick Controls style, and Kvantum has no QML
  # module, so LibrePods' window fails ("module kvantum is not installed")
  # and the app segfaults on exit. Give it Qt Quick's own Fusion style
  # instead.
  librepods =
    pkgs.symlinkJoin {
      name = "librepods-${pkgs.librepods.version}";
      paths = [ librepods-fixed ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/librepods \
          --unset QT_STYLE_OVERRIDE \
          --set QT_QUICK_CONTROLS_STYLE Fusion
      '';
    }
    // {
      inherit (pkgs.librepods) meta version;
    };
in
{
  home.packages = [ librepods ];

  # Start in the tray with the session, as its own autostart entry would
  # (`--hide`), but as a unit so it restarts if it crashes.
  systemd.user.services.librepods = {
    Unit = {
      Description = "LibrePods (AirPods tray app)";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe librepods} --hide";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Noise-control mode -> EasyEffects preset. LibrePods 0.2.5 has no way to
  # query the mode (librepods-ctl only sets it), but it logs every mode the
  # AirPods report ("Noise control mode received: ...NoiseCancellation"), at
  # info level, which is on by default. Follow that and load the AutoEq preset
  # measured in the same mode (home/services/media/easyeffects/autoeq).
  # Adaptive has no measurement; it sits closest to ANC.
  systemd.user.services.librepods-eq = lib.mkIf config.services.easyeffects.enable {
    Unit = {
      Description = "Load the AirPods EQ preset for LibrePods' noise-control mode";
      After = [ "librepods.service" ];
      PartOf = [ "librepods.service" ];
    };
    Service = {
      ExecStart = lib.getExe (
        pkgs.writeShellScriptBin "librepods-eq" ''
          sock="$XDG_RUNTIME_DIR/EasyEffectsServer"
          ${pkgs.systemd}/bin/journalctl --user -u librepods.service -f -n 0 -o cat \
            | while IFS= read -r line; do
                case "$line" in
                  *"Noise control mode received:"*) ;;
                  *) continue ;;
                esac
                case "$line" in
                  *NoiseCancellation* | *Adaptive*) preset="Apple AirPods Pro 2 (ANC)" ;;
                  *Transparency*) preset="Apple AirPods Pro 2 (Transparency)" ;;
                  *Off*) preset="Apple AirPods Pro 2 (Passive)" ;;
                  *) continue ;;
                esac
                if printf 'load_preset:output:%s\n' "$preset" \
                  | ${lib.getExe pkgs.socat} -t 1 - UNIX-CONNECT:"$sock" >/dev/null 2>&1; then
                  echo "loaded $preset"
                fi
              done
        ''
      );
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "librepods.service" ];
  };
}

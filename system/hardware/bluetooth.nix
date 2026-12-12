{ pkgs, ... }:
{
  hardware.bluetooth = {
    enable = true;
    package = pkgs.bluez5-experimental;
    settings = {
      # make Xbox Series X controller work
      General = {
        Enable = "Source,Sink,Media,Socket";
        Class = "0x000100";
        ControllerMode = "bredr";
        FastConnectable = true;
        JustWorksRepairing = "always";
        Privacy = "device";
        # Battery info for Bluetooth devices
        Experimental = true;
      };
    };
  };

  services.pipewire.wireplumber.extraConfig.bluetoothEnhancements = {
    # WirePlumber 0.5 key; the 0.4-era `bluez_monitor.properties` was ignored
    "monitor.bluez.properties" = {
      # LibrePods: a dummy AVRCP player lets AirPods' play/pause and ear
      # detection drive media. Replaces mpris-proxy, which conflicts with it.
      "bluez5.dummy-avrcp-player" = true;
      "bluez5.enable-sbc-xq" = true;
      "bluez5.enable-msbc" = true;
      "bluez5.enable-hw-volume" = true;
      "bluez5.headset-roles" = [
        "hsp_hs"
        "hsp_ag"
        "hfp_hf"
        "hfp_ag"
        "a2dp_sink"
        "a2dp_source"
      ];
    };
  };

  # https://github.com/NixOS/nixpkgs/issues/114222
  systemd.user.services.telephony_client.enable = false;
}

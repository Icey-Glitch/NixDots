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
        # "dual" (BR/EDR + LE). "bredr" was for old Xbox controller firmware;
        # current firmware pairs over LE, and bredr also blocks LE Audio. Set
        # back to "bredr" if a controller stops pairing.
        ControllerMode = "dual";
        FastConnectable = true;
        JustWorksRepairing = "always";
        Privacy = "device";
        # Battery info for Bluetooth devices
        Experimental = true;
      };
    };
  };

  services.pipewire.wireplumber.extraConfig.bluetoothEnhancements = {
    # WirePlumber 0.5 section name; the old 0.4 "bluez_monitor.properties"
    # was silently ignored.
    "monitor.bluez.properties" = {
      "bluez5.enable-sbc-xq" = true;
      "bluez5.enable-msbc" = true;
      "bluez5.enable-hw-volume" = true;
      "bluez5.roles" = [
        "hsp_hs"
        "hsp_ag"
        "hfp_hf"
        "hfp_ag"
        "a2dp_sink"
        "a2dp_source"
        # LE Audio
        "bap_sink"
        "bap_source"
      ];
    };
  };

  systemd.user.services.mpris-proxy = {
    description = "Mpris proxy";
    wantedBy = [ "default.target" ];
    serviceConfig.ExecStart = "${pkgs.bluez}/bin/mpris-proxy";
  };

  # https://github.com/NixOS/nixpkgs/issues/114222
  systemd.user.services.telephony_client.enable = false;
}

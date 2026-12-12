{
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./hyprland.nix
  ];

  boot = {
    kernelPackages = lib.mkForce pkgs.linuxPackages_latest;

    # LTE modem (Intel XMM7360) is unused; its iosm driver keeps it awake
    # ~100% of the time. See the wwan rfkill rule below.
    blacklistedKernelModules = [ "iosm" ];

    # Keep USB Bluetooth (btusb) out of autosuspend; combined with powertop and
    # S3/S4 sleep it otherwise drops out or wedges on resume.
    extraModprobeConfig = ''
      options btusb enable_autosuspend=0
    '';

    kernelParams = [
      "quiet"
      "loglevel=3"
      "systemd.show_status=auto"
      "rd.udev.log_level=3"
      # let idle PCIe links drop into L1 substates; the default policy keeps
      # them up and costs ~0.5-1 W on battery
      "pcie_aspm.policy=powersupersave"
      # lz4 decompresses faster than the default lzo, so resume from
      # hibernation reads the image back sooner. Built into the kernel
      # (CONFIG_CRYPTO_LZ4=y), so the initrd needs no extra module.
      "hibernate.compressor=lz4"
    ];

    # Skip the boot menu: it added 5 s to every boot and every resume from
    # hibernation. Hold Space at power-on to get it (older generations).
    loader.timeout = 0;
  };

  #nixpkgs.config.packageOverrides = pkgs: {
  #  intel-vaapi-driver = pkgs.intel-vaapi-driver.override { enableHybridCodec = true; };
  #};

  hardware = {
    enableRedistributableFirmware = true;

    graphics = lib.mkForce {
      enable = true;

      extraPackages = with pkgs; [
        libva
        intel-media-driver # LIBVA_DRIVER_NAME=iHD
        intel-vaapi-driver # LIBVA_DRIVER_NAME=i965 (older but works better for Firefox/Chromium)
        libvdpau-va-gl
        vulkan-loader
        vulkan-validation-layers
        vulkan-extension-layer
        vulkan-tools
      ];
      extraPackages32 = with pkgs.pkgsi686Linux; [
        libva-vdpau-driver
        libvdpau-va-gl
      ];
    };
  };

  programs.hyprland.settings = {
    misc = {
      vrr = lib.mkForce 2;
    };
    monitor = [
      "eDP-1, 1920x1080@60.02, 0x0, 1.5"
    ];
    decoration = {
      blur.enabled = lib.mkForce false;
      shadow.enabled = lib.mkForce false;
    };
  };

  # Hibernate into the swap partition (34 GB, RAM is 32 GB). Without this the
  # kernel never looks for an image on boot and a hibernated session is lost.
  boot.resumeDevice = "/dev/disk/by-uuid/540b2a27-b64c-4dee-89af-9848a56112cc";

  # Lid/power key: deep sleep first, hibernate after 2 h asleep. A
  # hibernate + resume cycle costs ~0.2 Wh and ~20 s, about what 20-30 min of
  # S3 costs, so short breaks stay instant and overnight sleep costs nothing.
  # On AC it never hibernates (HibernateOnACPower defaults to no).
  systemd = {
    sleep.settings.Sleep.HibernateDelaySec = "2h";

    # Intel Bluetooth (btusb) on the T480 can wedge across S3/S4 sleep.
    # Unload it cleanly before sleep and reload + restart bluetoothd on wake.
    services.bluetooth-sleep-prep = {
      description = "Unload btusb before sleep";
      wantedBy = [ "sleep.target" ];
      before = [ "sleep.target" ];
      unitConfig.DefaultDependencies = false;
      serviceConfig.Type = "oneshot";
      script = ''
        ${pkgs.systemd}/bin/systemctl stop bluetooth.service || true
        ${pkgs.kmod}/bin/modprobe -r btusb || true
      '';
    };

    services.bluetooth-resume = {
      description = "Reload btusb and restart bluetooth after sleep";
      wantedBy = [
        "suspend.target"
        "hibernate.target"
        "hybrid-sleep.target"
        "suspend-then-hibernate.target"
      ];
      after = [
        "suspend.target"
        "hibernate.target"
        "hybrid-sleep.target"
        "suspend-then-hibernate.target"
      ];
      unitConfig.DefaultDependencies = false;
      serviceConfig.Type = "oneshot";
      script = ''
        ${pkgs.kmod}/bin/modprobe btusb || true
        ${pkgs.systemd}/bin/systemctl restart bluetooth.service || true
      '';
    };
  };
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend-then-hibernate";
    HandlePowerKey = lib.mkForce "suspend-then-hibernate";
  };

  networking.hostName = "thinkpad";
  # no modem in use (see iosm above), so NetworkManager doesn't need it
  networking.modemmanager.enable = false;

  security.tpm2.enable = true;

  # powertop --auto-tune puts every USB device into autosuspend, so mice,
  # keyboards, and the internal Bluetooth adapter drop out or wedge on wake.
  # Turn it back off for HID devices and btusb.
  powerManagement.powertop.postStart = ''
    for intf in /sys/bus/usb/drivers/usbhid/*:* /sys/bus/usb/drivers/btusb/*:*; do
      ctl="$(readlink -f "$intf")/../power/control"
      [ -w "$ctl" ] && echo on > "$ctl" || true
    done
  '';

  environment.variables.LIBVA_DRIVER_NAME = "iHD";

  services = {
    # AirPods stem press -> F24, which hosts/thinkpad/hyprland.nix binds to
    # pause + mute (or unmute + resume); double squeeze (KEY_NEXTSONG) -> F23,
    # bound there to `next`. Both prefer Spotify over other players. BlueZ
    # exposes the AirPods' AVRCP controls as "AirPods Pro (AVRCP)", vendor
    # 004c product 2024; a squeeze sends KEY_PAUSECD while playing (KEY_PLAYCD
    # otherwise). Only that device is remapped, so keyboard media keys are
    # untouched.
    # (kanata, the other remapper here, is only enabled on io.)
    keyd = {
      enable = true;
      keyboards.airpods = {
        ids = [ "004c:2024" ];
        settings.main = {
          playcd = "f24";
          pausecd = "f24";
          playpause = "f24";
          nextsong = "f23";
        };
      };
    };

    # The quickshell bar turns the RAPL energy counters (package, cores,
    # graphics, DRAM, psys) into watts. The kernel makes them root-only
    # (CVE-2020-8694, "Platypus": they leak power side channels); single-user
    # laptop, so let `users` read them.
    udev.extraRules = ''
      SUBSYSTEM=="powercap", KERNEL=="intel-rapl:*", RUN+="${pkgs.coreutils}/bin/chgrp users /sys%p/energy_uj", RUN+="${pkgs.coreutils}/bin/chmod 0440 /sys%p/energy_uj"

      # Unused LTE modem: soft-block the WWAN slot (thinkpad_acpi turns the
      # card's radio off). Undo for a session with `rfkill unblock wwan`.
      ACTION=="add", SUBSYSTEM=="rfkill", ATTR{type}=="wwan", ATTR{soft}="1"

      # Built-in SD card reader (Realtek 0bda:0316): media polling keeps it
      # awake even when empty. Deauthorize it so the kernel never binds it.
      # Re-enable for a session: echo 1 | sudo tee /sys/bus/usb/devices/2-3/authorized
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="0bda", ATTR{idProduct}=="0316", ATTR{authorized}="0"

      # Keep USB Bluetooth controllers (class e0/01/01) out of USB autosuspend
      # across boot and post-sleep re-enumeration.
      ACTION=="add", SUBSYSTEM=="usb", ATTR{bDeviceClass}=="e0", ATTR{bDeviceSubClass}=="01", ATTR{bDeviceProtocol}=="01", ATTR{power/control}="on"
    '';

    # Lowers the CPU energy preference on battery (balanced -> balance_power)
    # and offers a power-saver profile. Only touches EPP/platform_profile, so
    # it coexists with throttled's PL1/PL2 and undervolt.
    power-profiles-daemon.enable = true;

    # Keep laptop audio light and prevent xruns/starvation on battery.
    pipewire = {
      inputDenoising.enable = false;
      extraConfig = {
        pipewire = {
          "10-clock-rates"."context.properties" = {
            "default.clock.allowed-rates" = [
              44100
              48000
            ];
            "default.clock.quantum" = 1024;
            "default.clock.min-quantum" = 256;
            "default.clock.max-quantum" = 2048;
          };
          "10-resample-quality"."stream.properties"."resample.quality" = 4;
        };
        pipewire-pulse."10-resample-quality"."stream.properties"."resample.quality" = 4;
        client."10-resample-quality"."stream.properties"."resample.quality" = 4;
      };
    };

    # for SSD/NVME
    fstrim.enable = true;
  };
}

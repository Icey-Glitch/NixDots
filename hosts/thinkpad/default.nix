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

    kernelParams = [
      "quiet"
      "loglevel=3"
      "systemd.show_status=auto"
      "rd.udev.log_level=3"
    ];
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

  networking.hostName = "thinkpad";

  security.tpm2.enable = true;

  # powertop --auto-tune puts every USB device into autosuspend, so mice and
  # keyboards drop out for a moment. Turn it back off for HID devices.
  powerManagement.powertop.postStart = ''
    for intf in /sys/bus/usb/drivers/usbhid/*:*; do
      ctl="$(readlink -f "$intf")/../power/control"
      [ -w "$ctl" ] && echo on > "$ctl" || true
    done
  '';

  environment.variables.LIBVA_DRIVER_NAME = "iHD";

  services = {
    scx.enable = true;
    # for SSD/NVME
    fstrim.enable = true;
  };
}

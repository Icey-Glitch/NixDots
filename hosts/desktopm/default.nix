{
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./hyprland.nix
    ./nix-builder.nix
  ];

  boot = {
    kernelPackages = lib.mkForce pkgs.linuxPackages_zen;
    kernelParams = [
      "quiet"
      "loglevel=3"
      "systemd.show_status=auto"
      "rd.udev.log_level=3"
      "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
    ];
    blacklistedKernelModules = [ "nouveau" ];
  };

  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl"
  '';

  services.xserver.videoDrivers = [ "nvidia" ];

  # Audio goes through the Volt 1. Hide the outputs that are never used: the
  # motherboard's optical out and the GPU's HDMI audio (the Acer's speakers).
  # Remove a match here to bring one back.
  services.pipewire.wireplumber.extraConfig."50-hide-unused-outputs"."monitor.alsa.rules" = [
    {
      matches = [
        { "node.name" = "alsa_output.pci-0000_00_1f.3.iec958-stereo"; }
        { "node.name" = "alsa_output.pci-0000_01_00.1.hdmi-stereo"; }
      ];
      actions.update-props."node.disabled" = true;
    }
  ];

  hardware = {
    cpu.intel.updateMicrocode = true;

    xone.enable = true;

    enableRedistributableFirmware = true;
  };

  programs.hyprland.settings = {
    cursor = {
      no_hardware_cursors = true;
    };
  };

  users.users.remotebuild = {
    isNormalUser = true;
    createHome = false;
    group = "remotebuild";

    openssh.authorizedKeys.keyFiles = [ ../../secrets/yubikey.pub ];
  };

  nix.settings.trusted-users = [ "remotebuild" ];

  users.groups.remotebuild = { };

  networking.hostName = "desktopm";
  virtualisation.docker.enable = true;

  security.tpm2.enable = true;

  services = {
    pcscd.enable = true;

    # for SSD/NVME
    fstrim.enable = true;
  };

  fileSystems."/mnt/more" = {
    device = "/dev/disk/by-uuid/df92131a-70a2-46b4-a3f5-34953b2c321e";
    fsType = "ext4";
    options = [
      # If you don't have this options attribute, it'll default to "defaults"
      # boot options for fstab. Search up fstab mount options you can use
      "users" # Allows any user to mount and unmount
      "nofail" # Prevent system from failing if this drive doesn't mount
    ];
  };
}

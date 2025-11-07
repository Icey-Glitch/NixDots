{
  self,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ./hyprland.nix
    ./power.nix
  ];

  age.secrets.spotify = {
    file = "${self}/secrets/spotify.age";
    owner = "icey";
    group = "users";
  };

  boot = {
    kernelParams = [
      "amd_pstate=active"
      "ideapad_laptop.allow_v4_dytc=Y"
      ''acpi_osi="Windows 2020"''
      "amdgpu.dcfeaturemask=0x8"
    ];
  };

  # nh default flake
  environment.variables.FLAKE = "/home/icey/Documents/code/dotfiles";

  hardware = {
    # xpadneo.enable = true;
    sensor.iio.enable = true;
  };

  networking.hostName = "io";

  security = {
    tpm2.enable = true;
    pam.services."sshd".howdy.enable = false;
  };

  services = {
    # for SSD/NVME
    fstrim.enable = true;

    howdy = {
      enable = true;
      control = "sufficient";
      settings = {
        core = {
          no_confirmation = true;
          abort_if_ssh = true;
        };
        video.dark_threshold = 90;
      };
    };

    linux-enable-ir-emitter.enable = true;
  };

  users.users =
    let
      ids = import "${self}/secrets/identities.nix";
    in
    {
      root.openssh.authorizedKeys.keys = [ ids.ganymede ];
      mihai.openssh.authorizedKeys.keys = [ ids.mihai-ganymede ];
    };
}

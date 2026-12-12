{
  pkgs,
  inputs,
  lib,
  ...
}:
let
  quickshell = inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;

  dependencies = with pkgs; [
    bash
    coreutils
    dconf # Colors.qml reads/watches the darkman color-scheme key
    gawk
    pciutils # lspci: PCI device names in the power table
    usbutils # lsusb: names for USB devices without a product string
    lsof
    ripgrep
    procps
    util-linux
  ];

  QML2_IMPORT_PATH = lib.concatStringsSep ":" [
    "${quickshell}/lib/qt-6/qml"
    "${pkgs.kdePackages.qtdeclarative}/lib/qt-6/qml"
    "${pkgs.kdePackages.kirigami.unwrapped}/lib/qt-6/qml"
  ];

  # One process per component, so a crash in one does not take the others down.
  # notifd owns the D-Bus notification name and the client socket. The others
  # reconnect to it on their own.
  mkService =
    name: extra:
    lib.recursiveUpdate {
      Unit = {
        Description = "Quickshell ${name}";
        PartOf = [
          "tray.target"
          "graphical-session.target"
        ];
        After = "graphical-session.target";
      };
      Service = {
        Environment = "PATH=/run/wrappers/bin:${lib.makeBinPath dependencies} QML2_IMPORT_PATH=${QML2_IMPORT_PATH} QSG_RHI_BACKEND=vulkan";
        ExecStart = "${lib.getExe quickshell} -p %h/.config/quickshell/${name}.qml";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    } extra;
in
{
  home.packages = [ quickshell ];

  # The QML lives next to this file; ship it with the generation so the
  # services work on a fresh machine without a manual symlink.
  xdg.configFile."quickshell".source = lib.cleanSourceWith {
    src = ./.;
    filter = path: _: !(lib.hasSuffix ".nix" path || lib.hasSuffix ".md" path);
  };

  home.sessionVariables.QML2_IMPORT_PATH = QML2_IMPORT_PATH;

  systemd.user.services = {
    # A stale socket file left by a crash would block notifd from binding.
    quickshell-notifd = mkService "notifd" {
      Service.ExecStartPre = "${pkgs.coreutils}/bin/rm -f %t/qs-notifd.sock";
    };
    quickshell-bar = mkService "bar" { };
    quickshell-sidebar = mkService "sidebar" { };
    quickshell-osd = mkService "osd" { };
  };
}

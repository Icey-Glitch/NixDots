# Sunbird: plugins for Discord Phoenix (https://github.com/sunbird-tools/sunbird).
#
# Upstream installs with `curl | sh`, which downloads Phoenix into ~/.local and
# re-downloads the loader on every launch. Here both are pinned instead: the
# loader is the release's prebuilt libphoenix-linux-x86_64.so (the `sunbird`
# tack pin, a fixed download, so nothing is compiled) and Phoenix is the build
# Sunbird lists as supported for it (see phoenix.nix). Nothing updates itself;
# `tack update sunbird` plus a Phoenix bump moves both. Plugins are still
# installed and updated from Settings -> Sunbird at runtime.
#
# The launcher does what upstream's sunbird-linux.sh does once the files are
# in place: LD_PRELOAD the loader into Discord. `--gate-only` sets
# SUNBIRD_GATE_ONLY, which gets past Phoenix's early-access gate without the
# plugin runtime, for when a plugin breaks on the current build.
{
  lib,
  callPackage,
  runCommand,
  patchelf,
  curl,
  writeShellScriptBin,
  makeDesktopItem,
  symlinkJoin,
  loaderSo, # libphoenix-linux-x86_64.so from the release
  version,
}:
let
  phoenix = callPackage ./phoenix.nix { };

  # The prebuilt loader links only glibc. Its desktop runtime dlopen()s
  # "libcurl.so.4" for plugin downloads and phoenix.fetch
  # (crates/runtime-desktop/src/fetch/curl.rs), and a dlopen from this library
  # searches its own RUNPATH, so curl's lib dir goes there.
  loader = runCommand "sunbird-loader-${version}" { nativeBuildInputs = [ patchelf ]; } ''
    mkdir -p $out/lib
    cp ${loaderSo} $out/lib/libphoenix.so
    chmod u+w $out/lib/libphoenix.so
    patchelf --add-rpath ${lib.getLib curl}/lib $out/lib/libphoenix.so
  '';

  launcher = writeShellScriptBin "sunbird" ''
    while [ "''${1:-}" = --gate-only ] || [ "''${1:-}" = --no-runtime ]; do
      export SUNBIRD_GATE_ONLY=1
      shift
    done
    export GST_PLUGIN_SYSTEM_PATH_1_0="${lib.makeSearchPath "lib/gstreamer-1.0" phoenix.gstPlugins}''${GST_PLUGIN_SYSTEM_PATH_1_0:+:$GST_PLUGIN_SYSTEM_PATH_1_0}"
    export LD_PRELOAD="${loader}/lib/libphoenix.so''${LD_PRELOAD:+:$LD_PRELOAD}"
    exec ${lib.getExe phoenix} "$@"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "sunbird";
      desktopName = "Sunbird";
      genericName = "Discord";
      comment = "Discord Phoenix with Sunbird plugins";
      exec = "sunbird %U";
      icon = "discord";
      startupWMClass = "com.discord.libdiscord";
      categories = [
        "Network"
        "InstantMessaging"
      ];
      mimeTypes = [ "x-scheme-handler/discord" ];
    })
    (makeDesktopItem {
      name = "sunbird-gate-only";
      desktopName = "Sunbird (access gate only)";
      comment = "Discord Phoenix past the access gate, without plugins";
      exec = "sunbird --gate-only %U";
      icon = "discord";
      startupWMClass = "com.discord.libdiscord";
      categories = [
        "Network"
        "InstantMessaging"
      ];
    })
  ];
in
symlinkJoin {
  name = "sunbird-${version}";
  paths = [ launcher ] ++ desktopItems;
  passthru = { inherit phoenix loader; };
  meta = {
    description = "Discord Phoenix with the Sunbird plugin loader";
    homepage = "https://github.com/sunbird-tools/sunbird";
    license = lib.licenses.eupl12;
    platforms = [ "x86_64-linux" ];
    mainProgram = "sunbird";
  };
}

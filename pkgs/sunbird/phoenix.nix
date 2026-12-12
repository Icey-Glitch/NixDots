# Discord Phoenix, Discord's native Rust client (early-access alpha), as
# distributed on Discord's own CDN. The build is the one Sunbird pins as
# supported (https://update.sunbird.tools/discord.json, distros.linux-x86_64):
# Phoenix changes almost daily, and the loader only knows builds it has been
# tested against. Bump version + hash together from that file.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  brotli,
  gnutar,
  # linked (DT_NEEDED) by discord-phoenix, the media core and CEF
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  libgbm,
  libpulseaudio,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  nspr,
  nss,
  pango,
  systemd,
  # dlopen()ed at runtime: GPUI's Vulkan/EGL + Wayland/X11 backends, fonts,
  # and the media core's PipeWire capture and VA-API video
  fontconfig,
  gst_all_1,
  libglvnd,
  libva,
  pipewire,
  vulkan-loader,
  wayland,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "discord-phoenix";
  version = "2.0.100825";

  src = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/x64/${finalAttrs.version}/full.distro";
    sha256 = "0d7c2f8b1e672ef96e0ed293e3a52b7ff204bc97ee136a5787fdfe57bdda5402";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    brotli
    gnutar
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    glib
    libgbm
    libpulseaudio
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
    pango
    stdenv.cc.cc.lib # libstdc++, libgcc_s
    systemd # libudev
  ];

  # dlopen()ed libraries, appended to the RUNPATH of every patched ELF:
  # executables *and* libraries, since a library's own dlopen only searches
  # its own RUNPATH (runtimeDependencies would reach executables only).
  # getLib: the default outputs of fontconfig and libva hold no .so.
  # GStreamer: discord-phoenix loads libgstreamer/app/video/allocators/va,
  # CEF's libffmpeg.so libgstaudio. Its plugins come from the launcher's
  # GST_PLUGIN_SYSTEM_PATH_1_0 (passthru.gstPlugins).
  appendRunpaths = map (p: "${lib.getLib p}/lib") [
    fontconfig
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base # app, video, allocators, audio
    gst_all_1.gst-plugins-bad # va
    libgbm
    libglvnd
    libva
    libxcb
    libxkbcommon
    pipewire
    vulkan-loader
    wayland
  ];

  # a brotli-compressed tar with everything under files/ (as install-discord.sh unpacks it)
  unpackPhase = ''
    runHook preUnpack
    mkdir source
    brotli -dc "$src" | tar -x -C source --strip-components=1 files
    runHook postUnpack
  '';
  sourceRoot = "source";

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -a . $out/
    runHook postInstall
  '';

  # prebuilt and stripped upstream; stripping again can break CEF
  dontStrip = true;

  # plugins Phoenix asks GStreamer for (libgstlibav, libgstfdkaac, va, ...)
  passthru.gstPlugins = with gst_all_1; [
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-libav
  ];

  meta = {
    description = "Discord Phoenix, Discord's native client (early-access alpha)";
    homepage = "https://discord.com";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "discord-phoenix";
  };
})

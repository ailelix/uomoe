# Repackages the prebuilt Linux release bundle from GitHub Releases.
# Bump with tool/packaging/bump_bin_packages.sh <version>.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  addDriverRunpath,
  makeWrapper,
  wrapGAppsHook3,
  alsa-lib,
  gtk3,
  libdrm,
  libepoxy,
  libgbm,
  libGL,
  libpulseaudio,
  libsecret,
  libsoup_3,
  libX11,
  libXi,
  libxcb,
  lz4,
  wayland,
  webkitgtk_4_1,
  xz,
  zlib,
}:

let
  version = "1.1.3";
  hashes = {
    x86_64-linux = "sha256-MHs1TVgnFGJ2j+Y/7nGuO2XoKNJ/FEkOfe0yYu3rITY=";
    aarch64-linux = "sha256-JlgvcArN6+dRgKyGqUoj9dLRE7BZv/97alJQbGwp1uY=";
  };
  arch =
    {
      x86_64-linux = "x64";
      aarch64-linux = "arm64";
    }
    .${stdenv.hostPlatform.system}
      or (throw "uomoe-bin: unsupported system ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "uomoe-bin";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ailelix/uomoe/releases/download/v${version}/uomoe-${version}-linux-${arch}.tar.gz";
    hash = hashes.${stdenv.hostPlatform.system};
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    gtk3
    libdrm
    libepoxy
    libgbm
    libGL
    libpulseaudio
    libsecret
    libsoup_3
    libX11
    libXi
    libxcb
    lz4
    stdenv.cc.cc.lib
    wayland
    webkitgtk_4_1
    xz
    zlib
  ];

  # Loaded with dlopen at runtime, so autoPatchelf cannot see them.
  runtimeDependencies = [
    libGL
    libpulseaudio
  ];

  # GPU drivers on NixOS (GL, VA-API for video decoding in mdk).
  appendRunpaths = [ "${addDriverRunpath.driverLink}/lib" ];

  # package:jni links libjvm, which only matters on Android.
  autoPatchelfIgnoreMissingDeps = [ "libjvm.so" ];

  dontConfigure = true;
  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/uomoe $out/bin
    cp -a uomoe data lib $out/lib/uomoe/

    install -Dm644 uk.felixchen.uomoe.desktop \
      $out/share/applications/uk.felixchen.uomoe.desktop
    install -Dm644 uk.felixchen.uomoe.png \
      $out/share/icons/hicolor/1024x1024/apps/uk.felixchen.uomoe.png

    runHook postInstall
  '';

  # Flutter resolves data/ and lib/ next to the real executable, so wrap it in
  # place instead of copying it into bin/.
  postFixup = ''
    makeWrapper $out/lib/uomoe/uomoe $out/bin/uomoe "''${gappsWrapperArgs[@]}"
  '';

  meta = {
    description = "Unofficial utility app for The University of Manchester (Canvas and Resource Booker)";
    homepage = "https://github.com/ailelix/uomoe";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "uomoe";
  };
}

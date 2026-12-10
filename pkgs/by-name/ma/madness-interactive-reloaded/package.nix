{
  lib,
  stdenv,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  fetchpatch,
  fetchurl,
  cmake,
  pkg-config,
  nasm,
  dbus,
  openal,
  xdg-utils,
  makeDesktopItem,
  copyDesktopItems,
  libGL,
  libxkbcommon,
  wayland,
  xorg,
  fontconfig,
}:

let
  #Get stripped down ffmpeg_5 for cutscene compatibility
  ffmpeg_5 = stdenv.mkDerivation rec {
    pname = "ffmpeg";
    version = "5.1.10";

    src = fetchurl {
      url = "https://ffmpeg.org/releases/ffmpeg-${version}.tar.xz";
      hash = "sha256-OSMG1vxF2rDp4OpVOB4HGELoOi+zHTIK7aQEd6d2YpM=";
    };

    nativeBuildInputs = [
      nasm
      pkg-config
    ];
    enableParallelBuilding = true;

    configureFlags = [
      "--enable-shared"
      "--disable-static"
      "--disable-programs"
      "--disable-doc"
      "--disable-encoders"
      "--disable-muxers"
      "--disable-devices"
      "--disable-filters"
      "--disable-network"
      "--enable-gpl"
      "--enable-version3"
    ];
  };

  # Build nativefiledialog-extended as a shared library with xdg-desktop-portal support
  nfd = stdenv.mkDerivation rec {
    pname = "nativefiledialog-extended";
    version = "1.2.1";

    src = fetchFromGitHub {
      owner = "btzy";
      repo = "nativefiledialog-extended";
      rev = "v${version}";
      hash = "sha256-GwT42lMZAAKSJpUJE6MYOpSLKUD5o9nSe9lcsoeXgJY=";
    };

    nativeBuildInputs = [
      cmake
      pkg-config
    ];
    buildInputs = [ dbus ];

    cmakeFlags = [
      "-DNFD_BUILD_TESTS=OFF"
      "-DNFD_INSTALL=OFF"
      "-DBUILD_SHARED_LIBS=ON"
      "-DNFD_PORTAL=ON"
    ];

    installPhase = ''
      mkdir -p $out/lib
      cp src/libnfd.so $out/lib/
    '';
  };
in
buildDotnetModule rec {
  pname = "madness-interactive-reloaded";
  version = "0.51.1-beta";

  src = fetchFromGitHub {
    owner = "studio-minus";
    repo = "madness-interactive-reloaded";
    rev = "v${version}";
    fetchSubmodules = true; # Automatically pulls src/BigGustave
    hash = "sha256-4LRCwnZJPxojoDCdBZ2dJmmMAiBubu98SvM+amY4wNo=";
  };

  patches = [
    # Harmony fix (PR #426)
    (fetchpatch {
      url = "https://github.com/studio-minus/madness-interactive-reloaded/commit/aaaba84f8fdb9bcd21e240827eea44c0ba14cf7c.patch";
      includes = [
        "src/MIR.sln"
        "src/MadnessInteractiveReloaded/MIR.csproj"
      ];
      hash = "sha256-MJS+Oob3jPcKbuwQ5Qk1/YO+Bm/7TCZLe6hi9wepgac=";
    })
  ];

  projectFile = "src/MadnessInteractiveReloaded/MIR.csproj";
  executables = [ "MIR" ];
  nugetDeps = ./deps.json;

  dotnet-sdk = dotnetCorePackages.sdk_9_0;
  dotnet-runtime = dotnetCorePackages.runtime_9_0;

  DOTNET_ROOT = "${dotnet-sdk}/share/dotnet";

  dotnetFlags = [
    "-p:PublishTrimmed=true"
    "-p:TrimMode=partial"
    "-p:DebugType=none"
  ];

  nativeBuildInputs = [ copyDesktopItems ];

  # Automatically injected into LD_LIBRARY_PATH by buildDotnetModule
  runtimeDeps = [
    ffmpeg_5
    openal
    nfd
    libGL
    libxkbcommon
    wayland
    xorg.libX11
    xorg.libXcursor
    xorg.libXrandr
    xorg.libXi
    xorg.libXinerama
    fontconfig
  ];

  makeWrapperArgs = [
    "--chdir"
    "${placeholder "out"}/lib/${pname}"
    "--prefix"
    "PATH"
    ":"
    "${lib.makeBinPath [ xdg-utils ]}"
  ];

  # Drop stray Windows FFmpeg DLLs if copied by the csproj
  postInstall = ''
    rm -f $out/lib/${pname}/*.dll.win* $out/lib/${pname}/avcodec-*.dll $out/lib/${pname}/avformat-*.dll
    ln -sf ${ffmpeg_5}/lib/lib*.so.* $out/lib/${pname}/
    install -Dm644 $out/lib/${pname}/resources/textures/icon.png $out/share/pixmaps/${pname}.png || true
  '';

  desktopItems = [
    (makeDesktopItem {
      name = pname;
      exec = "MIR";
      icon = pname;
      desktopName = "Madness Interactive Reloaded";
      comment = "Moddable action video game based on Madness Combat";
      categories = [
        "Game"
        "ActionGame"
      ];
    })
  ];

  meta = with lib; {
    description = "Moddable action video game based on Madness Combat";
    homepage = "https://studiominus.nl/madness-interactive-reloaded";
    license = with licenses; [
      gpl3Only
      mit
      asl20
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "MIR";
  };
}

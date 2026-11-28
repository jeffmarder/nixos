# Vocalinux: offline voice dictation (whisper.cpp), packaged from PyPI.
#
# Not on Flathub or in nixpkgs. Also packages its one missing dependency,
# pywhispercpp (Python bindings that build a bundled whisper.cpp).
#
# Speech models are downloaded by the app itself, into ~/.local/share.
#
# Updating: pinned on purpose, `nix flake update` never changes it. Bump
# `version`, set `hash = lib.fakeHash;`, run `nix build .#vocalinux`, and paste
# the hash from the error (same for pywhispercpp if vocalinux needs a newer one).
{
  lib,
  python3Packages,
  fetchPypi,
  cmake,
  ninja,
  wrapGAppsHook3,
  gobject-introspection,
  gtk3,
  libayatana-appindicator,
  libnotify,
  gtk-layer-shell,
  # Tools it shells out to, for typing text and capturing audio.
  wtype,
  ydotool,
  xdotool,
  xclip,
  xprop,
  wl-clipboard,
  pipewire,
  pulseaudio,
  wireplumber,
}:
let
  pywhispercpp = python3Packages.buildPythonPackage rec {
    pname = "pywhispercpp";
    version = "1.5.1";
    pyproject = true;

    src = fetchPypi {
      inherit pname version;
      hash = "sha256-XfiX5d2dnxaAT8k3vYW59YgKCymlX4hDWF4OA9dhleU=";
    };

    # Build tools come from Nix, not pip; `repairwheel` is only for Windows wheels.
    postPatch = ''
      substituteInPlace pyproject.toml \
        --replace-fail '"ninja",' "" \
        --replace-fail '"cmake>=3.12",' "" \
        --replace-fail '"repairwheel",' ""
    '';

    build-system = with python3Packages; [
      setuptools
      setuptools-scm
      wheel
    ];
    nativeBuildInputs = [
      cmake
      ninja
    ];
    dontUseCmakeConfigure = true; # setup.py drives CMake itself

    # setup.py turns every environment variable into a -D CMake flag.
    # Static whisper.cpp keeps the extension self-contained (no RPATH needed);
    # no -march=native, so the result runs on every machine.
    env = {
      PYWHISPERCPP_VERSION = version;
      BUILD_SHARED_LIBS = "OFF";
      GGML_NATIVE = "OFF";
      CMAKE_GENERATOR = "Ninja";
    };

    dependencies = with python3Packages; [
      numpy
      requests
      tqdm
      platformdirs
    ];

    doCheck = false; # tests download speech models
    pythonImportsCheck = [
      "_pywhispercpp"
      "pywhispercpp.model"
    ];

    meta = {
      description = "Python bindings for whisper.cpp";
      homepage = "https://github.com/absadiki/pywhispercpp";
      license = lib.licenses.mit;
    };
  };
in
python3Packages.buildPythonApplication rec {
  pname = "vocalinux";
  version = "0.18.6";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-j4e1KAr5JN9s5pmkzKbH0Objn2Zsd3Ztd5Kqon2TqOA=";
  };

  build-system = with python3Packages; [ setuptools ];

  nativeBuildInputs = [
    wrapGAppsHook3
    gobject-introspection
  ];
  buildInputs = [
    gtk3
    libayatana-appindicator
    libnotify
    gtk-layer-shell
  ];

  dependencies =
    (with python3Packages; [
      pynput
      evdev
      requests
      pysocks
      numpy
      pyaudio
      pygobject3
      psutil
    ])
    ++ [ pywhispercpp ];

  # One wrapper (GTK + Python), with the helper tools on PATH as a fallback.
  dontWrapGApps = true;
  preFixup = ''
    makeWrapperArgs+=("''${gappsWrapperArgs[@]}" --suffix PATH : ${
      lib.makeBinPath [
        wtype
        ydotool
        xdotool
        xclip
        xprop
        wl-clipboard
        pipewire
        pulseaudio
        wireplumber
      ]
    })
  '';

  postInstall = ''
    install -Dm644 vocalinux.desktop -t $out/share/applications
    install -Dm644 resources/icons/scalable/vocalinux.svg -t $out/share/icons/hicolor/scalable/apps
  '';

  doCheck = false; # the suite needs a display, audio and input devices
  pythonImportsCheck = [ "vocalinux" ];

  meta = {
    description = "Offline voice dictation for Linux";
    homepage = "https://github.com/VocaHQ/vocalinux";
    license = lib.licenses.agpl3Only;
    mainProgram = "vocalinux";
    platforms = lib.platforms.linux;
  };
}

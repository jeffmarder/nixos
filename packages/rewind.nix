# Rewind: browse and restore earlier versions of files from the Snapper
# snapshots of /home (base/disk.nix). My own app: github.com/jeffmarder/rewind.
#
# Two parts, like the Arch/Gentoo packages:
# - the app (PySide6/QML), run as the user;
# - a privileged helper, started on demand by the system bus (D-Bus +
#   systemd + polkit files, wired up in base/disk.nix). It only shows the
#   caller their own home as it was in each snapshot.
#
# NixOS differences:
# - The helper's code lives in this store path, not /usr/lib/rewind.
# - The app looks for the KDE Quick Controls style inside PySide6's own Qt,
#   where it never is on NixOS, and would fall back to Fusion: set it, and
#   put qqc2-desktop-style on the QML path (wrapQtAppsHook).
{
  lib,
  python3Packages,
  python3,
  fetchFromGitHub,
  qt6,
  kdePackages,
}:
let
  # The helper runs isolated (-IB): an interpreter that has jeepney built in.
  helperPython = python3.withPackages (ps: [ ps.jeepney ]);
in
python3Packages.buildPythonApplication rec {
  pname = "rewind";
  version = "0.1.1";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "jeffmarder";
    repo = "rewind";
    tag = "v${version}";
    hash = "sha256-6E71IUCKJz2E8QloM7ACTSDzRtn6pIm5+5XXOGYfW5I=";
  };

  build-system = [ python3Packages.setuptools ];
  dependencies = with python3Packages; [
    pyside6
    jeepney
  ];

  nativeBuildInputs = [ qt6.wrapQtAppsHook ];
  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtsvg
    kdePackages.qqc2-desktop-style # native KDE look for buttons and menus
  ];

  postInstall = ''
    # The helper: its own root-owned copy of the code (as helper/install.sh
    # does), with the paths pointed at this store path.
    lib=$out/lib/rewind
    install -d $lib/python/rewind/helper
    install -m 0644 src/rewind/__init__.py src/rewind/safeopen.py $lib/python/rewind/
    install -m 0644 src/rewind/helper/{__init__,core,service}.py $lib/python/rewind/helper/
    install -m 0755 helper/rewind-helper $lib/rewind-helper
    substituteInPlace $lib/rewind-helper \
      --replace-fail '#!/usr/bin/python3' '#!${helperPython.interpreter}' \
      --replace-fail /usr/lib/rewind/python $lib/python

    install -Dm644 helper/io.github.jeffmarder.Rewind.Helper1.conf -t $out/share/dbus-1/system.d/
    install -Dm644 helper/io.github.jeffmarder.Rewind.Helper1.service -t $out/share/dbus-1/system-services/
    install -Dm644 helper/rewind-helper.service -t $out/lib/systemd/system/
    install -Dm644 helper/io.github.jeffmarder.Rewind.policy -t $out/share/polkit-1/actions/
    substituteInPlace \
      $out/share/dbus-1/system-services/io.github.jeffmarder.Rewind.Helper1.service \
      $out/lib/systemd/system/rewind-helper.service \
      --replace-fail /usr/lib/rewind/rewind-helper $lib/rewind-helper
    substituteInPlace $out/lib/systemd/system/rewind-helper.service \
      --replace-fail file:///usr/share/doc/rewind/README.md https://github.com/jeffmarder/rewind

    install -Dm644 data/io.github.jeffmarder.Rewind.desktop -t $out/share/applications/
    install -Dm644 data/io.github.jeffmarder.Rewind.metainfo.xml -t $out/share/metainfo/
    install -Dm644 data/io.github.jeffmarder.Rewind.svg -t $out/share/icons/hicolor/scalable/apps/
    # "Browse History" / "View Previous Versions" in Dolphin's right-click menu
    install -Dm644 integrations/dolphin/rewind-{folder,file}.desktop -t $out/share/kio/servicemenus/
  '';

  # Python apps: wrap once, with both the Python and the Qt environment.
  dontWrapQtApps = true;
  preFixup = ''
    makeWrapperArgs+=("''${qtWrapperArgs[@]}" --set-default QT_QUICK_CONTROLS_STYLE org.kde.desktop)
  '';

  nativeCheckInputs = [ python3Packages.pytestCheckHook ];
  preCheck = ''
    export QT_QPA_PLATFORM=offscreen HOME=$TMPDIR
    export PYTHONPATH=$PWD/src:$PWD/tests:$PYTHONPATH
  '';
  # The build sandbox runs with no-new-privileges and forbids setuid bits.
  disabledTests = [
    "test_no_new_privs_process_is_refused"
    "test_ordinary_process_is_allowed"
    "test_setuid_and_sticky_bits_are_not_restored"
  ];
  pythonImportsCheck = [ "rewind" ];

  meta = {
    description = "Browse and restore earlier versions of your files from Btrfs/Snapper home snapshots";
    homepage = "https://github.com/jeffmarder/rewind";
    license = lib.licenses.gpl3Plus;
    mainProgram = "rewind";
    platforms = lib.platforms.linux;
  };
}

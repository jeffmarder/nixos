# Brother QL-1100 label printer: Brother's proprietary CUPS driver (32-bit i386).
#
# Same files as the AUR `brother-ql1100` package. Brother re-packed the RPM since
# the AUR recorded its checksum; the payload was compared section-by-section
# against the working Arch install (identical code and data).
#
# Patches:
# - 32-bit binaries get a Nix i686 glibc as interpreter (they only need libc).
# - The Perl filters locate themselves by assuming /opt/...; they get absolute
#   store paths and an explicit PATH instead.
# - The binaries themselves hard-code /opt/brother/PTouch/<model>/inf, so the
#   printer module (users/jsm/label-printer.nix) links that path to $out with
#   systemd-tmpfiles.
#
# Updating: pinned on purpose, `nix flake update` never changes it. When Brother
# publishes a new version (support.brother.com -> QL-1100 -> Downloads -> Linux),
# change `version` (and the dlfp folder in `url` if it moved), set
# `hash = lib.fakeHash;`, run `nix build .#brother-ql1100`, and paste the hash
# from the error. Its dependencies (CUPS, Ghostscript, Perl, glibc) update with nixpkgs.
{
  lib,
  stdenvNoCC,
  fetchurl,
  rpmextract,
  patchelf,
  perl,
  coreutils,
  gnused,
  gnugrep,
  file,
  ghostscript,
  which,
  pkgsi686Linux,
}:
let
  model = "ql1100";
  glibc32 = pkgsi686Linux.glibc;
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "brother-ql1100";
  version = "2.1.4-1";

  src = fetchurl {
    url = "https://download.brother.com/welcome/dlfp100574/ql1100pdrv-${finalAttrs.version}.i386.rpm";
    hash = "sha256-NtaS8jZUZy0yNdomieZ0JNzDBjvpq/4SR9gHXPY6jI8=";
  };

  nativeBuildInputs = [
    rpmextract
    patchelf
  ];

  unpackPhase = ''
    runHook preUnpack
    rpmextract $src
    runHook postUnpack
  '';

  dontBuild = true;
  dontStrip = true; # 32-bit binaries, already stripped
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    dir=$out/opt/brother/PTouch/${model}
    mkdir -p $out/opt $out/bin $out/lib/cups/filter $out/share/cups/model/Brother $out/share/doc/${finalAttrs.pname}
    cp -r opt/brother $out/opt/
    cp usr/bin/* $out/bin/

    # Installer leftovers: printcap/lpadmin setup is handled by CUPS/NixOS.
    rm $dir/inf/setupPrintcappt1 $dir/cupswrapper/cupswrapper${model}
    mv $dir/LICENSE_*.txt $out/share/doc/${finalAttrs.pname}/

    for f in $dir/lpd/rastertobrpt1 $dir/lpd/brpapertoolcups $out/bin/*; do
      patchelf --set-interpreter ${glibc32}/lib/ld-linux.so.2 --set-rpath ${glibc32}/lib "$f"
    done

    # Perl scripts: real interpreter, explicit PATH, no /opt or $0 path guessing.
    path='${
      lib.makeBinPath [
        coreutils
        gnused
        gnugrep
        file
        ghostscript
        which
      ]
    }'":$out/bin"
    for f in $dir/cupswrapper/brother_lpdwrapper_${model} $dir/lpd/filter_${model}; do
      sed -i "1c#!${perl}/bin/perl\n\$ENV{PATH} = \"$path\";" "$f"
    done

    substituteInPlace $dir/cupswrapper/brother_lpdwrapper_${model} \
      --replace-fail 'my $basedir = `readlink $0`;' "my \$basedir = \"$dir/\";" \
      --replace-fail 'my $PRINTER=$basedir;' 'my $PRINTER="${model}";'

    substituteInPlace $dir/lpd/filter_${model} \
      --replace-fail 'my $PRINTER = $0;' 'my $PRINTER = "${model}";' \
      --replace-fail 'my $BR_PRT_PATH = Cwd::realpath ($0);' "my \$BR_PRT_PATH = \"$dir/\";" \
      --replace-fail '/usr/bin/pdf2ps' '${ghostscript}/bin/pdf2ps'

    ln -s $dir/cupswrapper/brother_lpdwrapper_${model} $out/lib/cups/filter/
    ln -s $dir/cupswrapper/brother_${model}_printer_en.ppd $out/share/cups/model/Brother/

    runHook postInstall
  '';

  passthru = {
    inherit model;
    ppd = "Brother/brother_${model}_printer_en.ppd";
  };

  meta = {
    description = "Brother QL-1100 label printer CUPS driver";
    homepage = "https://support.brother.com/g/b/producttop.aspx?c=us&lang=en&prod=lpql1100eus";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "i686-linux"
    ];
  };
})

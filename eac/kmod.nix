{
  stdenv,
  lib,
  zstd,
  # Options
  kernel,
  pname,
  version,
  src,
  extraPassthru ? { },
  ...
}:
stdenv.mkDerivation (finalAttrs: {
  inherit pname version src;

  nativeBuildInputs = [ zstd ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib/modules/${kernel.modDirVersion}/extra
    cp -r lib/modules/${kernel.modDirVersion}/extramodules/* $out/lib/modules/${kernel.modDirVersion}/extra/

    # EAC refuses to load unsigned modules whose companion .cer is missing; an empty file is enough.
    find $out/lib/modules/${kernel.modDirVersion}/extra \
      \( -name '*.ko' -o -name '*.ko.zst' -o -name '*.ko.xz' \) -print0 |
      while IFS= read -r -d "" mod; do
        case "$mod" in
          *.zst | *.xz) mod="''${mod%.*}" ;;
        esac
        touch "$mod.cer"
      done

    runHook postInstall
  '';

  passthru = {
    inherit kernel;
  }
  // extraPassthru;
})

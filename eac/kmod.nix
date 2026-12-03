{
  stdenv,
  lib,
  zstd,
  kmod,
  # Options
  kernel,
  pname,
  version,
  src,
  userspaceDependency ? null,
  ...
}:
stdenv.mkDerivation (finalAttrs: {
  inherit pname version src;
  sourceRoot = ".";

  nativeBuildInputs = [
    zstd
    kmod
  ];
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    grep -Fx 'depend = linux-cachyos-eac=${kernel.version}' .PKGINFO
    ${lib.optionalString (userspaceDependency != null) ''
      grep -Fx 'depend = ${userspaceDependency}=${version}' .PKGINFO
    ''}
    mkdir -p $out/lib/modules/${kernel.modDirVersion}/extra
    cp -r usr/lib/modules/${kernel.modDirVersion}/extramodules/* $out/lib/modules/${kernel.modDirVersion}/extra/

    # Nixpkgs' aggregator expects .cer paths. No extra certificate is added:
    # the stock kernel already decides which appended signatures it trusts.
    find $out/lib/modules/${kernel.modDirVersion}/extra \
      \( -name '*.ko' -o -name '*.ko.zst' -o -name '*.ko.xz' \) -print0 |
      while IFS= read -r -d "" mod; do
        test "$(modinfo -F sig_id "$mod")" = 'PKCS#7'
        ${lib.optionalString (userspaceDependency != null) ''
          test "$(modinfo -F version "$mod")" = '${version}'
        ''}
        case "$mod" in
          *.zst | *.xz) mod="''${mod%.*}" ;;
        esac
        touch "$mod.cer"
      done

    runHook postInstall
  '';

  passthru = {
    inherit kernel;
  };
})

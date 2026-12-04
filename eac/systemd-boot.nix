{
  stdenv,
  lib,
  zstd,
  version,
  src,
  ...
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "systemd-boot-cachyos-signed";
  inherit version src;
  sourceRoot = ".";

  nativeBuildInputs = [ zstd ];
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    install -Dm644 usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed $out/systemd-bootx64.efi

    runHook postInstall
  '';
})

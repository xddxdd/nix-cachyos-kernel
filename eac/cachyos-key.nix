{
  stdenv,
  lib,
  zstd,
  src,
  ...
}:
let
  versions = lib.importJSON ./version.json;
in
stdenv.mkDerivation {
  pname = "cachyos-eac-signing-key";
  version = versions.cachyos-eac-signing-key.version;
  inherit src;
  sourceRoot = ".";

  nativeBuildInputs = [ zstd ];

  installPhase = ''
    runHook preInstall

    install -Dm644 usr/share/cachyos-eac/cachyos-eac-ca.der $out/cachyos-eac-ca.der
    install -Dm644 usr/share/cachyos-eac/cachyos-eac-ca.crt $out/cachyos-eac-ca.crt

    runHook postInstall
  '';
}

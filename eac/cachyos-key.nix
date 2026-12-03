{
  stdenv,
  lib,
  fetchurl,
  zstd,
  ...
}:
let
  versions = lib.importJSON ./version.json;
in
stdenv.mkDerivation {
  pname = "cachyos-eac-signing-key";
  version = versions.cachyos-eac-signing-key.version;
  src = fetchurl {
    inherit (versions.cachyos-eac-signing-key) url hash;
  };
  sourceRoot = ".";

  nativeBuildInputs = [ zstd ];

  installPhase = ''
    runHook preInstall

    install -Dm644 usr/share/cachyos-eac/cachyos-eac-ca.der $out/cachyos-eac-ca.der

    runHook postInstall
  '';
}

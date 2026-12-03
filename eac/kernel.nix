{
  stdenv,
  lib,
  zstd,
  kmod,
  linux,
  # Source inputs
  version,
  src,
  headerSrc,
  modDirVersionSuffix ? "-cachyos-eac",
  ...
}:
let
  modDirVersion = "${version}${modDirVersionSuffix}";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "linux-cachyos-eac";
  inherit version src;

  nativeBuildInputs = [
    zstd
    kmod
  ];

  dontFixup = true;

  outputs = [
    "out"
    "dev"
    "modules"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out $modules $dev
    rm -f lib/modules/${modDirVersion}/pkgbase
    mv lib/modules/${modDirVersion}/vmlinuz $out/bzImage
    mv lib $modules/lib

    tar xf ${headerSrc}
    mv usr/lib $dev/lib
    ln -sf $dev/lib/modules/${modDirVersion}/build/vmlinux $dev/vmlinux

    depmod -b "$modules" "${modDirVersion}"
    touch $modules/lib/modules/${modDirVersion}/modules.cer

    runHook postInstall
  '';

  passthru = rec {
    # build.nix
    inherit version modDirVersion;
    kernelPatches = [ ];
    inherit (linux) config configfile;
    target = "bzImage";
    buildDTBs = false;
    moduleBuildDependencies = [ ]; # Custom modules dont work with EAC
    commonMakeFlags = [ ];
    withRust = false;
    baseVersion = lib.head (lib.splitString "-rc" version);
    kernelOlder = lib.versionOlder baseVersion;
    kernelAtLeast = lib.versionAtLeast baseVersion;
    installTargetFor = "install";

    # generic.nix
    features = {
      efiBootStub = true;
      netfilterRPFilter = true;
      ia32Emulation = true;
    };
    # FIXME
    inherit (linux) commonStructuredConfig structuredExtraConfig;
    extraMakeFlags = [ ];
    isLTS = false;
    isZen = false;
  };
})

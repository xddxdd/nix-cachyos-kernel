{
  runCommand,
  jq,
  openssl,
  sbsigntool,
  zstd,
  packages,
  open,
  legacy,
  amd,
}:
let
  inherit (packages) linuxPackages-cachyos-eac cachyos-eac-signing-key systemd-boot-cachyos-signed;
  kernel = linuxPackages-cachyos-eac.kernel;
  drivers = linuxPackages-cachyos-eac.nvidiaPackages;
in
assert open.hardware.nvidia.package.version == drivers.stable.open.version;
assert legacy.hardware.nvidia.package.version == drivers.legacy_580.mod.version;
assert !amd.hardware.nvidia.enabled;
runCommand "cachyos-eac-check"
  {
    nativeBuildInputs = [
      jq
      openssl
      sbsigntool
      zstd
    ];
  }
  ''
    ca=${cachyos-eac-signing-key}/cachyos-eac-ca.crt
    der=${cachyos-eac-signing-key}/cachyos-eac-ca.der
    # A CA rotation requires review, not just a changed package hash.
    echo "2decb6430e3ad1221a4e6fd32000297f13be51dc76ab76f41f26fe44c5e836ad  $der" | sha256sum -c
    openssl x509 -in "$ca" -outform DER | cmp - "$der"
    sbverify --cert "$ca" ${kernel}/bzImage
    sbverify --cert "$ca" ${systemd-boot-cachyos-signed}/systemd-bootx64.efi
    cmp ${systemd-boot-cachyos-signed}/systemd-bootx64.efi \
      ${open.systemd.package}/lib/systemd/boot/efi/systemd-bootx64.efi

    for spec in ${open.system.build.toplevel} ${legacy.system.build.toplevel} ${amd.system.build.toplevel}; do
      cmp ${kernel}/bzImage "$spec/kernel"
      test -s "$spec/initrd"
      jq -e --arg init "$spec/init" '
        ."org.nixos.bootspec.v1"
        | .init == $init and (
          .kernelParams | index("lockdown=integrity") != null
          and index("module.sig_enforce=1") != null
          and index("iommu.passthrough=0") != null
          and index("sysctl.kernel.kexec_load_disabled=1") != null
        )
      ' "$spec/boot.json"
    done
    for pair in open legacy; do
      case "$pair" in
        open) src=${drivers.stable.open.src}; spec=${open.system.build.toplevel} ;;
        legacy) src=${drivers.legacy_580.mod.src}; spec=${legacy.system.build.toplevel} ;;
      esac
      mkdir "$pair"
      tar xf "$src" -C "$pair"
      for module in "$pair"/usr/lib/modules/${kernel.modDirVersion}/extramodules/*.ko*; do
        cmp "$module" "$spec/kernel-modules/lib/modules/${kernel.modDirVersion}/extra/''${module##*/}"
      done
    done
    touch "$out"
  ''

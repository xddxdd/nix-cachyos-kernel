{
  callPackage,
  lib,
  fetchurl,
  linuxPackagesFor,
  linuxPackages,
  zfs,
  systemd,
  runCommand,
  python3Packages,
  OVMFFull,
  ...
}:
let
  versions = lib.importJSON ./version.json;
  fetchPackage =
    name:
    fetchurl {
      inherit (versions.${name}) hash;
      urls = [
        versions.${name}.url
        "https://nl.mirror.cx/cachyos/repo/x86_64/cachyos/${baseNameOf versions.${name}.url}"
      ];
    };
in
rec {
  linux-cachyos-eac = callPackage ./kernel.nix {
    version = versions.linux-cachyos-eac.version;
    src = fetchPackage "linux-cachyos-eac";
    headerSrc = fetchPackage "linux-cachyos-eac-headers";
  };

  linuxPackages-cachyos-eac =
    let
      kmodFor =
        n:
        let
          name = "linux-cachyos-eac-${n}";
          metadata = versions.${name};
        in
        callPackage ./kmod.nix {
          kernel = linux-cachyos-eac;
          pname = name;
          version = metadata.driverVersion or metadata.version;
          src = fetchPackage name;
          userspaceDependency = metadata.userspaceDependency or null;
        };
      openModule = kmodFor "nvidia-open";
      legacyModule = kmodFor "nvidia-580xx";
      drivers = linuxPackages.nvidiaPackages;
      withModule =
        kind: module: candidates:
        let
          driver = lib.findFirst (p: p.version == module.version) null candidates;
        in
        if driver == null then
          throw "CachyOS EAC: no NVIDIA userspace ${module.version} in nixpkgs for ${module.pname}."
        else
          driver.overrideAttrs (old: {
            # Do not expose nixpkgs-built modules for the other driver flavour.
            passthru =
              removeAttrs old.passthru [
                "mod"
                "open"
              ]
              // {
                ${kind} = module;
              }
              // lib.optionalAttrs (kind == "open") {
                mod = throw "CachyOS EAC: this driver requires hardware.nvidia.open = true.";
              };
          });
    in
    (linuxPackagesFor linux-cachyos-eac).extend (
      final: prev: rec {
        nvidia_x11 = nvidiaPackages.stable;
        nvidia_x11_beta = throw "CachyOS EAC does not ship a signed NVIDIA beta module.";
        nvidia_x11_latest = nvidiaPackages.latest;
        nvidia_x11_legacy580 = nvidiaPackages.legacy_580;
        nvidia_x11_production = nvidiaPackages.production;
        nvidia_x11_vulkan_beta = throw "CachyOS EAC does not ship a signed NVIDIA Vulkan beta module.";
        nvidia_x11_beta_open = nvidia_x11_beta;
        nvidia_x11_latest_open = nvidiaPackages.latest.open;
        nvidia_x11_production_open = nvidiaPackages.production.open;
        nvidia_x11_stable_open = nvidiaPackages.stable.open;
        nvidia_x11_vulkan_beta_open = nvidia_x11_vulkan_beta;
        nvidiaPackages = rec {
          legacy_580 = withModule "mod" legacyModule [ drivers.legacy_580 ];
          stable = withModule "open" openModule [
            drivers.production
            drivers.new_feature
            drivers.beta
          ];
          latest = stable;
          production = stable;
        };

        r8125 = kmodFor "r8125";

        # Use userspace ZFS to not rebuild kmod
        zfs_cachyos = zfs.overrideAttrs (old: {
          postInstall =
            let
              kmod = kmodFor "zfs";
            in
            (old.postInstall or "")
            + ''
              ln -sf ${kmod}/lib/modules $out/lib/modules
            '';
          passthru = old.passthru // {
            kernelModuleAttribute = "zfs_cachyos";
          };
          meta = old.meta // {
            broken = false;
          };
        });
      }
    );

  # Signed bootloaders
  systemd-boot-cachyos-signed = callPackage ./systemd-boot.nix {
    version = versions.systemd-boot-cachyos-signed.version;
    src = fetchPackage "systemd-boot-cachyos-signed";
  };

  systemd-with-signed-bootloader = systemd.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      rm -rf $out/lib/systemd/boot/efi
      install -Dm644 \
        ${systemd-boot-cachyos-signed}/systemd-bootx64.efi \
        $out/lib/systemd/boot/efi/systemd-bootx64.efi
    '';
  });

  # Utilities for testing secure boot
  cachyos-eac-signing-key = callPackage ./cachyos-key.nix {
    src = fetchPackage "cachyos-eac-signing-key";
  };
  ovmf-vars-cachyos = runCommand "ovmf-vars-cachyos.fd" { } ''
    ${python3Packages.virt-firmware}/bin/virt-fw-vars \
      -i ${OVMFFull.fd}/FV/OVMF_VARS.fd \
      --enroll-cert ${cachyos-eac-signing-key}/cachyos-eac-ca.der \
      --no-microsoft \
      --add-db a0baa8a3-041d-48a8-bc87-c36d121b5e3d ${cachyos-eac-signing-key}/cachyos-eac-ca.der \
      --secure-boot \
      -o $out
  '';
}

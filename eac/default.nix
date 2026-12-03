{
  callPackage,
  lib,
  fetchurl,
  linuxPackagesFor,
  zfs,
  systemd,
  runCommand,
  python3Packages,
  OVMFFull,
  ...
}:
let
  versions = lib.importJSON ./version.json;
in
rec {
  linux-cachyos-eac = callPackage ./kernel.nix {
    version = versions.linux-cachyos-eac.version;
    src = fetchurl {
      inherit (versions.linux-cachyos-eac) url hash;
    };
    headerSrc = fetchurl {
      inherit (versions.linux-cachyos-eac-headers) url hash;
    };
  };

  linuxPackages-cachyos-eac =
    let
      kmodFor =
        n: extraPassthru:
        callPackage ./kmod.nix {
          kernel = linux-cachyos-eac;
          pname = n;
          version = extraPassthru.version or versions."linux-cachyos-eac-${n}".version;
          src = fetchurl {
            inherit (versions."linux-cachyos-eac-${n}") url hash;
          };
          extraPassthru = builtins.removeAttrs extraPassthru [ "version" ];
        };
    in
    (linuxPackagesFor linux-cachyos-eac).extend (
      final: prev: rec {
        nvidia_x11 = nvidiaPackages.stable;
        nvidia_x11_beta = nvidiaPackages.beta;
        nvidia_x11_latest = nvidiaPackages.latest;
        nvidia_x11_production = nvidiaPackages.production;
        nvidia_x11_vulkan_beta = nvidiaPackages.vulkan_beta;
        nvidia_x11_beta_open = nvidiaPackages.beta.open;
        nvidia_x11_latest_open = nvidiaPackages.latest.open;
        nvidia_x11_production_open = nvidiaPackages.production.open;
        nvidia_x11_stable_open = nvidiaPackages.stable.open;
        nvidia_x11_vulkan_beta_open = nvidiaPackages.vulkan_beta.open;
        nvidiaPackages = rec {
          legacy_580 = prev.nvidiaPackages.legacy_580.overrideAttrs (old: {
            passthru = old.passthru // {
              mod = kmodFor "nvidia-580xx" { inherit (old) version; };
              open = kmodFor "nvidia-open" { inherit (old) version; };
            };
          });
          stable = legacy_580;
          beta = legacy_580;
          latest = legacy_580;
          production = legacy_580;
          vulkan_beta = vulkan_beta;
        };

        r8125 = kmodFor "r8125" { };

        # Use userspace ZFS to not rebuild kmod
        zfs_cachyos = zfs.overrideAttrs (old: {
          postInstall =
            let
              kmod = kmodFor "zfs" { };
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
    src = fetchurl {
      inherit (versions.systemd-boot-cachyos-signed) url hash;
    };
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
  cachyos-eac-signing-key = callPackage ./cachyos-key.nix { };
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

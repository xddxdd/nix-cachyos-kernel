{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.cachyos-eac;
  packages = pkgs.cachyosKernels;
  eac = packages.linuxPackages-cachyos-eac;
  nvidia = config.hardware.nvidia;
  driver = if nvidia.open then eac.nvidiaPackages.stable else eac.nvidiaPackages.legacy_580;
  nvidiaModule = if nvidia.open then driver.open else driver.mod;
  nvidiaMatches =
    !nvidia.enabled
    || (
      nvidia.package.version == nvidiaModule.version
      && (if nvidia.open then nvidia.package.open or null else nvidia.package.mod or null) == nvidiaModule
    );
in
{
  options.cachyos-eac = {
    enable = lib.mkEnableOption ''
      the CachyOS-signed EAC kernel for this NixOS configuration
    '';
    enableBootloader = lib.mkOption {
      type = lib.types.bool;
      default = config.cachyos-eac.enable;
      description = "Enable CachyOS-signed systemd-boot loader";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      boot.kernelPackages = eac;
      boot.zfs.package = lib.mkDefault eac.zfs_cachyos;
      hardware.nvidia = lib.mkIf nvidia.enabled {
        open = lib.mkDefault true;
        branch = lib.mkDefault (if nvidia.open then "stable" else "legacy_580");
      };

      boot.kernelParams = lib.mkAfter [
        "lockdown=integrity"
        "lsm=landlock,lockdown,yama,integrity,bpf"
        "iommu.passthrough=0"
        "intel_iommu=on"
        "module.sig_enforce=1"
        "sysctl.kernel.kexec_load_disabled=1"
      ];
      boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;
      # Do not activate across the signed and normal kernels/driver stacks.
      system.switch.inhibitors.cachyos-eac =
        eac.kernel.modDirVersion
        + lib.optionalString nvidia.enabled "-${nvidiaModule.pname}-${nvidiaModule.version}";

      assertions = [
        {
          assertion =
            config.boot.kernelPackages.kernel == eac.kernel
            && config.boot.loader.systemd-boot.enable
            && config.cachyos-eac.enableBootloader
            && config.boot.kernelPatches == [ ];
          message = "cachyos-eac requires the unmodified CachyOS EAC kernel and signed systemd-boot.";
        }
        {
          assertion = nvidiaMatches;
          message = "cachyos-eac requires matching NVIDIA userspace and the official signed CachyOS module.";
        }
        {
          assertion =
            !nvidiaMatches
            || lib.all (
              pkg:
              lib.elem pkg (
                [
                  eac.r8125
                  eac.zfs_cachyos
                ]
                ++ lib.optional nvidia.enabled nvidiaModule
              )
            ) config.boot.extraModulePackages;
          message = "cachyos-eac only supports the official CachyOS NVIDIA, Realtek r8125 and ZFS extra modules.";
        }
      ];
    })
    (lib.mkIf cfg.enableBootloader {
      boot.loader.systemd-boot.enable = true;
      systemd.package = packages.systemd-with-signed-bootloader;
    })
  ];
}

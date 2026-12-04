# How to use ZFS modules

> Note: CachyOS-patched ZFS module may fail to compile from time to time. Most compilation failures are caused by incompatibilities between kernel and ZFS. Please check [ZFS upstream issues](https://github.com/openzfs/zfs/issues) for any compatibility reports, and try switching between `zfs_2_3`, `zfs_unstable` and `zfs_cachyos`.

To use ZFS module with `linuxPackages-cachyos-*` provided by this flake, point `boot.zfs.package` to `config.boot.kernelPackages.zfs_cachyos`.

```nix
{
  outputs = { nix-cachyos-kernel, ... }: {
    nixosConfigurations.example = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        (
          { pkgs, ... }:
          {
            nixpkgs.overlays = [ nix-cachyos-kernel.overlays.pinned ];
            boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest;

            # ZFS config
            boot.supportedFilesystems.zfs = true;
            boot.zfs.package = config.boot.kernelPackages.zfs_cachyos;

            # ... your other configs
          }
        )
      ];
    };
  };
}
```

If you want to construct your own `linuxPackages` attrset with `linuxKernel.packagesFor (path to your kernel)`, such as for customizing your kernel, you can directly reference the `zfs-cachyos` attribute in this flake's `packages` / `legacyPackages` output, or the `cachyosKernels` overlay:

```nix
{
  outputs = { nix-cachyos-kernel, ... }: {
    nixosConfigurations.example = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        (
          { pkgs, ... }:
          let
            kernel = pkgs.cachyosKernels.linux-cachyos-latest.override {
              # Your own customizations
            };
          in
          {
            nixpkgs.overlays = [ nix-cachyos-kernel.overlays.pinned ];
            boot.kernelPackages = (pkgs.linuxKernel.packagesFor kernel).extend (final: prev: {
              zfs_cachyos = pkgs.cachyosKernels.zfs-cachyos.override {
                inherit kernel;
              };
            });

            # ZFS config
            boot.supportedFilesystems.zfs = true;
            boot.zfs.package = config.boot.kernelPackages.zfs_cachyos;

            # ... your other configs
          }
        )
      ];
    };
  };
}
```

> If you are still running into issues, see [this comment](https://github.com/xddxdd/nix-cachyos-kernel/issues/67#issuecomment-4305704829) for a possible workaround.

## Help! My ZFS module is failing to build!

In most cases, failing to build ZFS module is caused by CachyOS not updating patches for the latest kernel version. The only option is to wait for CachyOS team to update the patches.

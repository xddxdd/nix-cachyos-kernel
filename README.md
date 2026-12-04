# Nix packages for CachyOS Kernel

This repo contains Linux kernels with both [CachyOS patches](https://github.com/CachyOS/kernel-patches) and [CachyOS tunings](https://github.com/CachyOS/linux-cachyos), as well as [CachyOS-patched ZFS module](https://github.com/CachyOS/zfs).

[(Experimental) EAC-compatible kernel is also available.](docs/eac.md)

## Which kernel versions are provided?

This repo provides the following kernel variants, consistent with the [upstream definitions](https://github.com/CachyOS/linux-cachyos?tab=readme-ov-file#kernel-variants--schedulers):

```bash
└───packages
    └───x86_64-linux
        # Latest kernel, provides all LTO/CPU arch variants
        ├───linux-cachyos-latest
        ├───linux-cachyos-latest-x86_64-v2
        ├───linux-cachyos-latest-x86_64-v3
        ├───linux-cachyos-latest-x86_64-v4
        ├───linux-cachyos-latest-zen4
        ├───linux-cachyos-latest-lto
        ├───linux-cachyos-latest-lto-x86_64-v2
        ├───linux-cachyos-latest-lto-x86_64-v3
        ├───linux-cachyos-latest-lto-x86_64-v4
        ├───linux-cachyos-latest-lto-zen4
        # LTS kernel, provides all LTO/CPU arch variants
        ├───linux-cachyos-lts
        ├───linux-cachyos-lts-x86_64-v2
        ├───linux-cachyos-lts-x86_64-v3
        ├───linux-cachyos-lts-x86_64-v4
        ├───linux-cachyos-lts-zen4
        ├───linux-cachyos-lts-lto
        ├───linux-cachyos-lts-lto-x86_64-v2
        ├───linux-cachyos-lts-lto-x86_64-v3
        ├───linux-cachyos-lts-lto-x86_64-v4
        ├───linux-cachyos-lts-lto-zen4
        # Latest kernel with BORE scheduler, all LTO/CPU arch variants
        ├───linux-cachyos-bore
        ├───linux-cachyos-bore-x86_64-v2
        ├───linux-cachyos-bore-x86_64-v3
        ├───linux-cachyos-bore-x86_64-v4
        ├───linux-cachyos-bore-zen4
        ├───linux-cachyos-bore-lto
        ├───linux-cachyos-bore-lto-x86_64-v2
        ├───linux-cachyos-bore-lto-x86_64-v3
        ├───linux-cachyos-bore-lto-x86_64-v4
        ├───linux-cachyos-bore-lto-zen4
        # Additional CachyOS kernel variants
        ├───linux-cachyos-bmq
        ├───linux-cachyos-bmq-lto (no binary cache)
        ├───linux-cachyos-deckify
        ├───linux-cachyos-deckify-lto (no binary cache)
        ├───linux-cachyos-eevdf
        ├───linux-cachyos-eevdf-lto (no binary cache)
        ├───linux-cachyos-hardened
        ├───linux-cachyos-hardened-lto (no binary cache)
        ├───linux-cachyos-rc
        ├───linux-cachyos-rc-lto (no binary cache)
        ├───linux-cachyos-rt-bore
        ├───linux-cachyos-rt-bore-lto (no binary cache)
        ├───linux-cachyos-server
        ├───linux-cachyos-server-lto (no binary cache)
        # ZFS module matching CachyOS kernels
        ├───zfs-cachyos
        ├───zfs-cachyos-lto
        ├───zfs-cachyos-lts
        ├───zfs-cachyos-lts-lto
        ├───zfs-cachyos-hardened
        ├───zfs-cachyos-hardened-lto (no binary cache)
        ├───zfs-cachyos-rc
        ├───zfs-cachyos-rc-lto (no binary cache)
        # EAC compatible kernels and bootloaders
        ├───linux-cachyos-eac
        ├───systemd-boot-cachyos-signed
        └───systemd-with-signed-bootloader
```

The kernel versions are automatically kept in sync with upstream CachyOS releases via a daily GitHub Action (see [update.py](update.py) and [update-eac.py](update-eac.py)), so once CachyOS updates their kernels, this repo will automatically catch up.

Use `nix flake show github:xddxdd/nix-cachyos-kernel/release` to see the current effective versions.

The kernels ending in `-lto` have Clang+ThinLTO enabled.

For each linux kernel entry under `packages`, we have a corresponding `linuxPackages` entry under `legacyPackages` for easier use in your NixOS configuration, e.g.:

- `linux-cachyos-latest` -> `inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-latest`
- `linux-cachyos-lts-lto` -> `inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-lts-lto`

## Documentation

- [How to use kernels in this repo](docs/kernel.md)
- [Setup binary cache to avoid recompiling kernels](docs/binary-cache.md)
- [How to use ZFS modules](docs/zfs.md)
- [How to customize kernel options](docs/customize.md)
- [CachyOS EAC on NixOS (Experimental)](docs/eac.md)

## License

GPLv2.
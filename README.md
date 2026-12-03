# Nix packages for CachyOS Kernel

This repo contains Linux kernels with both [CachyOS patches](https://github.com/CachyOS/kernel-patches) and [CachyOS tunings](https://github.com/CachyOS/linux-cachyos), as well as [CachyOS-patched ZFS module](https://github.com/CachyOS/zfs).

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
        └───zfs-cachyos-rc-lto (no binary cache)
```

The kernel versions are automatically kept in sync with upstream CachyOS releases via a daily GitHub Action (see [update.py](update.py)), so once CachyOS updates their kernels, this repo will automatically catch up.

Use `nix flake show github:xddxdd/nix-cachyos-kernel/release` to see the current effective versions.

The kernels ending in `-lto` have Clang+ThinLTO enabled.

For each linux kernel entry under `packages`, we have a corresponding `linuxPackages` entry under `legacyPackages` for easier use in your NixOS configuration, e.g.:

- `linux-cachyos-latest` -> `inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-latest`
- `linux-cachyos-lts-lto` -> `inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-lts-lto`

## How to use kernels

#### Flakes

Add the `release` branch of this repo to the inputs section of your `flake.nix`:

```nix
{
  inputs = {
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    # Do not override its nixpkgs input, otherwise there can be mismatch between patches and kernel version
  }
}
```

The `release` branch contains the latest kernel that has been built by my [Hydra CI](https://hydra.lantian.pub/jobset/lantian/nix-cachyos-kernel) and is present in binary cache.

> If you want the absolute latest version with or without binary cache, use the `master` branch (default branch) instead:
>
> ```nix
> {
>   inputs = {
>     nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel";
>   }
> }
> ```

Add the repo's overlay in your NixOS configuration, this will expose the packages in this flake as `pkgs.cachyosKernels.*`.

```nix
{
  outputs = { nix-cachyos-kernel, ... }: {
    nixosConfigurations.example = inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        (
          { pkgs, ... }:
          {
            nixpkgs.overlays = [
              # Use the exact nixpkgs revision as defined in this repo to ensure binary cache hits.
              nix-cachyos-kernel.overlays.pinned

              # Alternatively, use nixpkgs from your environment, nixpkgs.config will apply.
              # Note: may not hit binary cache; kernel will need to be built locally.
              # nix-cachyos-kernel.overlays.default

              # Only use one of the two overlays!
            ];

            # ... your other configs
          }
        )
      ];
    };
  };
}
```

Then specify `pkgs.cachyosKernels.linuxPackages-cachyos-latest` (or other variants you'd like) in your `boot.kernelPackages` option.

> **`pinned` overlay is recommended** to ensure binary cache hits. The `pinned` overlay uses the exact nixpkgs revision defined in this flake, matching what was used to build the cached kernels. With the `default` overlay, a different nixpkgs revision may cause cache misses and trigger local kernel compilation even if a cached kernel is available.
>
> Use `pinned` if:
>
> - You want to ensure that you can fetch kernel from binary cache.
> - You want to make sure that the kernel can be built successfully.
>
> Use `default` if:
>
> - You want to avoid initializing multiple instances of nixpkgs.
> - You want to use latest kernel modules that are just merged/updated within nixpkgs.
> - You want to customize `nixpkgs.config` options.

#### Non-Flakes

This flake is usable in non-flakes nix configuration using npins and the following snippet:

Npins commands:
```bash
npins init
npins add github xddxdd nix-cachyos-kernel
```

```nix
let
  sources = import ./npins/default.nix;
  cachy-source = import sources.nix-cachyos-kernel;
  cachy-kernel =
    cachy-source.outputs.legacyPackages.x86_64-linux.linuxPackages-cachyos-bore-lto-x86_64-v3;
in
{
  boot.kernelPackages = cachy-kernel;
}
```

You may also fetch the flakes directly using fetchFromGitHub,
but note that you will have to manually update the revision and hash to update your kernel, which is tedious.


### Binary cache

The binary cache is automatically configured via [`nixConfig`](flake.nix:12-19) in this flake, so Nix will prompt you to accept it when you first use this repo.

I'm running a Hydra CI to build the kernels and push them to my Attic binary cache. You can see the build status here: <https://hydra.lantian.pub/jobset/lantian/nix-cachyos-kernel>

Due to build capacity limitations, LTO variants of the less used kernels (`bmq`, `deckify`, `eevdf`, `hardened`, `rc`, `rt-bore`, `server`) are not built.

If you prefer to manually configure the binary cache (or are not using flakes), add the following config:

```nix
{
  nix.settings.substituters = [ "https://cache.lantian.pub/lantian" ];
  nix.settings.trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
}
```

**Important:** As with all binary caches, after adding binary cache to your NixOS configuration, please apply your settings once before enabling CachyOS kernel, so that the binary cache settings can take effect.

#### Alternative binary cache

> Disclaimer: I cannot guarantee the security or availability of these binary caches not maintained by me.

[@bahrom04](https://github.com/bahrom04) is also providing CachyOS kernel builds mirrored from this repo. See [#89](https://github.com/xddxdd/nix-cachyos-kernel/issues/89) for details.

```nix
{
  nix.settings.substituters = [ "https://cache.xinux.uz" ];
  nix.settings.trusted-public-keys = [ "cache.xinux.uz:BXCrtqejFjWzWEB9YuGB7X2MV4ttBur1N8BkwQRdH+0=" ];
}
```

### Example configuration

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

            # Binary cache is auto-configured via nixConfig in flake.nix,
            # no additional binary cache config is needed.

            # ... your other configs
          }
        )
      ];
    };
  };
}
```

### Help! My kernel is failing to build!

In most cases, failing to build a kernel is caused by version mismatch between CachyOS patches and nixpkgs kernel version. (e.g. hardened 6.18 kernel as of 2025-12-12)

Common symptoms are:

- "File not found" error, which indicates that CachyOS patches for given kernel version/variant are unavailable.
- Failures/conflicts when applying patches, which indicates that CachyOS patches are for an older kernel version.

If this is the case, the build will be automatically fixed once versions are in sync again.

## How to use ZFS modules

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

### Help! My ZFS module is failing to build!

In most cases, failing to build ZFS module is caused by CachyOS not updating patches for the latest kernel version. The only option is to wait for CachyOS team to update the patches.

## How to customize CachyOS kernel

The kernels provided in this flake can be overridden to use your own kernel source. This is helpful if you want to use a kernel version not available in Nixpkgs, or customize CachyOS optimization settings in [kernel-cachyos/mkCachyKernel.nix](kernel-cachyos/mkCachyKernel.nix).

### Available Arguments

The following arguments can be passed to `mkCachyKernel`:

#### Required Arguments

- **`pname`**: Package name for the kernel
- **`version`**: Kernel version string
- **`src`**: Kernel source derivation
- **`cachyosConfigFile`**: CachyOS kernel config file to use as defconfig. See [CachyOS linux-cachyos repo](https://github.com/CachyOS/linux-cachyos) for available configs.
- **`cachyosPatchesSrc`**: Source of [CachyOS kernel-patches](https://github.com/CachyOS/kernel-patches), rooted at the directory for your kernel's major.minor version.

#### Optional Arguments

**Compiler & Optimization:**

- **`lto`**: Link-Time Optimization setting. Options: `"none"` (default), `"thin"`, or `"full"`. Non-`"none"` values use Clang.
- **`processorOpt`**: Processor optimization level. Options: `"x86_64-v1"` (default), `"x86_64-v2"`, `"x86_64-v3"`, `"x86_64-v4"`, `"zen4"`, or `"native"` (requires impure environment).
- **`autofdo`**: AutoFDO (Automatic Feedback-Directed Optimization) settings. Options:
  - `false` (default): Disable AutoFDO
  - `true`: Enable AutoFDO for profiling performance patterns only
  - `./path/to/autofdo/profile`: Enable AutoFDO with specified profile (requires `lto != "none"`)

> AutoFDO hasn't been fully tested. Please report issue if you encounter any.

**CachyOS Fine Tuning Settings:**

- **`cpusched`**: CPU scheduler. Options: `"eevdf"` (default), `"bore"`, `"bmq"`, `"rt"`, `"rt-bore"` or `null` to disable.
- **`kcfi`**: Enable Kernel Control Flow Integrity. Default: `false`.
- **`hzTicks`**: Timer frequency. Options: `"1000"` (default), `"100"`, `"250"`, `"300"`, `"500"`, `"600"`, `"750"`, or `null` to disable.
- **`performanceGovernor`**: Enable performance governor. Default: `false`.
- **`tickrate`**: Tick rate. Options: `"full"` (default), `"periodic"`, `"idle"`, or `null` to disable.
- **`preemptType`**: Preemption type. Options: `"full"` (default), `"lazy"`, `"voluntary"`, `"none"`, or `null` to disable.
- **`ccHarder`**: Enable harder compiler optimizations. Default: `true`.
- **`bbr3`**: Enable BBR3 TCP congestion control. Default: `false`.
- **`hugepage`**: Huge page settings. Options: `"always"` (default), `"madvise"`, or `null` to disable.

**CachyOS Additional Patch Settings:**

- **`hardened`**: Apply hardened security patches. Default: `false`.
- **`rt`**: Apply real-time patches. Default: `false`.
- **`acpiCall`**: Apply ACPI call patches. Default: `false`.
- **`handheld`**: Apply handheld-specific patches. Default: `false`.

**Patch Control:**

- **`prePatch`**: Shell commands to run before applying patches. Default: `""`.
- **`patches`**: List of additional patches to apply. Default: `[ ]`.
- **`postPatch`**: Shell commands to run after applying patches. Default: `""`.

**Module Settings:**

- **`autoModules`**: Build as many components as possible as kernel modules, including disabled ones. Default: `true`.
- **`zfsVariant`**: CachyOS kernel variant whose ZFS module is built into the corresponding `linuxPackages` entry (see `zfs-cachyos/version.json`). Default: `"latest"`.

**Other Options:**

Additional arguments are passed through to `buildLinux` from nixpkgs. See [nixpkgs/pkgs/os-specific/linux/kernel/generic.nix](https://github.com/NixOS/nixpkgs/blob/master/pkgs/os-specific/linux/kernel/generic.nix) for available options.

### Example Usage

```nix
{
  kernel = pkgs.cachyosKernels.linux-cachyos-latest.override {
    pname = "linux-cachyos-with-custom-source";
    version = "6.12.34";
    src = pkgs.fetchurl {
      # ...
    };

    # Customize CachyOS settings
    cpusched = "bore";
    lto = "thin";
    processorOpt = "x86_64-v3";
    hzTicks = "1000";
    bbr3 = true;
    hardened = false;

    # Additional args are available. See kernel-cachyos/mkCachyKernel.nix
  };

  # For non-LTO kernels
  kernelPackages = pkgs.linuxKernel.packagesFor kernel;


  # For LTO kernels, helpers.kernelModuleLLVMOverride fixes compilation for some
  # out-of-tree modules in nixpkgs.
  kernelPackagesWithLTOFix = let
    # helpers.nix provides a few utilities for building kernel with LTO.
    # I haven't figured out a clean way to expose it in flakes.
    helpers = pkgs.callPackage "${inputs.nix-cachyos-kernel.outPath}/helpers.nix" {};
  in helpers.kernelModuleLLVMOverride (pkgs.linuxKernel.packagesFor kernel);
}
```

## CachyOS EAC on NixOS (Experimental)

This integration provides exact NVIDIA userspace matching for the official signed Open and 580xx kernel modules, a declarative NixOS module for the signed EAC boot chain, and an independent compatibility module for Epic's unmodified installer.

The implementation builds on the original work by Lan Tian (xddxdd) and contributors, with additional integration and hardware testing by Nonetrix and Yuna404.

### Setup

Add the flake input and the two modules directly to the host's `modules` list
in `flake.nix`. The example below follows the kernel flake's pinned nixpkgs; if
your flake already defines `nixpkgs`, retain that input instead of replacing it.

```nix
{
  inputs.cachyos.url = "github:xddxdd/nix-cachyos-kernel";
  inputs.nixpkgs.follows = "cachyos/nixpkgs";

  outputs = { nixpkgs, cachyos, ... }: {
    nixosConfigurations.my-pc = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        cachyos.nixosModules.cachyos-eac
        cachyos.nixosModules.epic-eac
        { nixpkgs.overlays = [ cachyos.overlays.pinned ]; }
      ];
    };
  };
}
```

In `configuration.nix`, enable the options:

```nix
cachyos-eac.enable = true;
services.epic-eac.enable = true;
```

**AMD or Intel graphics:** keep your usual graphics settings. Do not select
an NVIDIA driver.

**NVIDIA Turing or newer (including RTX 50):** allow the unfree NVIDIA
userspace in nixpkgs and add:

```nix
services.xserver.videoDrivers = [ "nvidia" ];
hardware.nvidia.open = true;
```

**NVIDIA Maxwell, Pascal or Volta:** use the same NVIDIA configuration, but
set `hardware.nvidia.open = false;` for the official `580xx` module. Leave
`hardware.nvidia.package` unset in both cases so the module selects the
matching userspace.

The EAC package pins and NVIDIA userspace requirements are recorded in
[`eac/version.json`](eac/version.json). The hardware-tested combination is
`7.3.5-2-cachyos-eac` with NVIDIA Open `620.73.04`; the corresponding legacy
userspace is `580.196.07`. The EAC updater checks that matching NVIDIA userspace
is available before advancing the EAC pins. The proposed integration temporarily
retains the tested kernel rather than pairing a newer signed module with an
incompatible userspace. Never mix driver versions. Older GPUs, setups requiring
both NVIDIA flavours, and arbitrary out-of-tree modules are not supported. The
signed r8125 and ZFS modules use the existing NixOS options.

#### Secure Boot and deployment

Use x86_64 UEFI, Secure Boot, TPM 2.0 and IOMMU.
Follow [CachyOS's Secure Boot guide for EAC](https://wiki.cachyos.org/configuration/easy_anti_cheat/#if-you-already-use-secure-boot)
to add the official CachyOS CA to `db` without replacing your existing keys.
The module does not enroll any keys. Keep BitLocker recovery keys or LUKS
passphrases available before changing firmware trust. Do not re-sign the EAC
kernel or bootloader, or generate a self-signed UKI for this configuration.

A second bootloader is optional; the module neither requires Limine nor
configures coexistence. If you already use Limine, GRUB or Lanzaboote, a
**dedicated EFI system partition (ESP)** keeps their files separate. Native
systemd-boot can replace the fallback loader on the ESP it manages.

Use `nixos-rebuild build --flake .#my-pc` to check the configuration without
installing it, replacing `my-pc` with your host name. On a dedicated EAC
installation, use `nixos-rebuild boot` and reboot for a kernel or driver change.
Native systemd-boot manages generations and lets you select an older one. Do
not use a normal-kernel `switch` from the running EAC stack or the reverse.
If you already have working EAC, follow the
[reversible migration and hardware checklist](docs/eac-migration.md) instead of
rebuilding against your current ESP.

### Epic EAC service only

If you already have an EAC boot setup, add just `cachyos.nixosModules.epic-eac`
to `modules` in `flake.nix` and set `services.epic-eac.enable = true;` in your
NixOS config. This module needs no overlay and does not select a kernel,
NVIDIA driver or bootloader, or touch Secure Boot keys.

On x86_64 NixOS with glibc and a writable `/usr`, the module sets up the FHS
directories with systemd-tmpfiles, nix-ld for the unmodified Linux executables,
and NixOS's standard polkit/pkexec integration. It adds no authorization rules.
Rebuild, then use the official launcher to install EAC and approve its
authorization prompt. A graphical session needs a polkit agent to show it.
If nix-ld was just enabled, start a new login session before launching the game.
Games that require the signed, measured Linux v2 boot chain still check that
independently.

Epic owns the binary, systemd units and installation state. The installed
socket starts the service on demand; an inactive service outside a game is
normal. Rebuilds do not overwrite or reinstall Epic's files, and disabling
this option does not uninstall them. For `service installation failed with 4`,
check the installer's `service.log`; after installation, use
`systemctl status easyanticheat_eos.socket` and
`journalctl -u easyanticheat_eos.service`.

### Validation

`nix flake check` built the AMD and both NVIDIA examples, verified the EFI
signatures and compared installed NVIDIA modules byte for byte with the
official archives. The Intel configuration was evaluated. An OVMF guest
booted with both modules through signed systemd-boot, with Secure Boot and a
virtual TPM, and loaded r8125 and ZFS under signature enforcement.

**Hardware-tested (RTX 5080, 3 December 2026):** The original integration
branch booted with Secure Boot enabled and NVIDIA Open `620.73.04`. Two
candidate BootSpec entries and the initial native NixOS systemd-boot
installation were tested. Fortnite worked on the native generation 179
before and after a same-configuration `nixos-rebuild boot` and reboot.
A subsequent rebuild with a benign configuration change created generation
180, which booted with the expected configuration, kernel and NVIDIA driver;
the official Epic socket was active without reinstalling EAC. Gameplay on
generation 180 has not been separately confirmed in the reported test results.
Limine was tested as an independent rescue entry before the native installation.

These hardware tests used the original integration branch, before merging the
newer upstream nixpkgs revision. The merged contribution passed `nix flake check`;
its hardware validation remains separate. A fresh Epic installation, updates to
a different kernel/driver pair, and automatic bootloader coexistence on a shared
ESP remain untested. AMD and legacy NVIDIA were build-tested, not hardware-tested.

The optional VM test checked socket activation and file preservation after
NixOS reactivation and reboot, using a mock socket and service, not Epic software:
`nix build --impure --no-link --expr '(import ./eac/test-epic-eac.nix) (toString ./.)'`.

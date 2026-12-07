# CachyOS EAC on NixOS (Experimental)

This flake provides two NixOS modules for games that use Epic's Easy Anti-Cheat (EAC):

- `cachyos-eac` installs the signed CachyOS kernel and bootloader that EAC expects.
- `epic-eac` lets Epic's official installer run on NixOS.

Use both modules for a new setup. If you already have a working EAC boot chain, use only `epic-eac`.

This integration builds on the original work by Lan Tian (xddxdd) and contributors, with integration and hardware testing by Nonetrix and Yuna404.

> This integration is experimental. Back up your boot files and keep a recovery method before changing Secure Boot or bootloader settings.

## Requirements

- An x86_64 UEFI system with Secure Boot, TPM 2.0 and IOMMU enabled.
- Using `systemd-boot` bootloader. If you use other bootloaders, it might be possible to chain `systemd-boot` to them, but that isn't covered by this guide.
- The official CachyOS CA added to Secure Boot's `db`. Follow [CachyOS's Secure Boot guide for EAC](https://wiki.cachyos.org/configuration/easy_anti_cheat/#if-you-already-use-secure-boot). Do not replace your existing keys.
- For NVIDIA, an official driver that matches the signed kernel module.

The module does not enroll any Secure Boot keys. Keep your BitLocker recovery key or LUKS passphrase available before changing firmware trust. Do not re-sign the EAC kernel or bootloader, and do not generate a self-signed UKI.

## Setup

Add the flake input and both modules to your `flake.nix`:

```nix
{
  inputs = {
    cachyos.url = "github:xddxdd/nix-cachyos-kernel";
    # Follow the nixpkgs revision this flake was built against.
    nixpkgs.follows = "cachyos/nixpkgs";
  };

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

Then enable both modules in `configuration.nix`:

```nix
{ ... }:
{
  cachyos-eac.enable = true;
  services.epic-eac.enable = true;
}
```

### EAC as Separate Specialisation

To use a separate specialisation for EAC gaming, you can enable signed systemd-boot and signed kernel separately:

```nix
{ ... }:
{
  # Main configuration
  cachyos-eac.enableBootloader = true;

  # Specialisation
  specialisation.eac-gaming.configuration = {
    cachyos-eac.enable = true;
    services.epic-eac.enable = true;
  };
}
```

### Graphics

**AMD or Intel:** keep your usual graphics settings and do not select an NVIDIA driver.

**NVIDIA Turing or newer, including RTX 50:** use the open kernel module:

```nix
{ ... }:
{
  nixpkgs.config.allowUnfree = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia.open = true;
}
```

**NVIDIA Maxwell, Pascal or Volta:** use the same settings with `hardware.nvidia.open = false;`.

Leave `hardware.nvidia.package` unset. The module selects the matching driver for you. Do not mix driver versions.

Older GPUs, systems that need both NVIDIA driver flavours, and arbitrary out-of-tree kernel modules are not supported.

## Install and boot

Check the configuration first:

```bash
nixos-rebuild build --flake .#my-pc
```

If it builds, install the boot entries and reboot:

```bash
sudo nixos-rebuild boot --flake .#my-pc
sudo reboot
```

You must reboot your computer so that the new kernel is used.

systemd-boot keeps old generations, so you can select an earlier one from the boot menu if something goes wrong.

## Setup Epic EAC service

Make sure you added `cachyos.nixosModules.epic-eac` NixOS module to your configuration, then enable `epic-eac` service:

```nix
{ ... }:
{
  services.epic-eac.enable = true;
}
```

This module [configures some options](../eac/modules/epic-eac.nix) so that Epic's EAC service can run normally on NixOS. It doesn't install EAC service itself, that is done by Epic's official launcher.

After applying the new config, run the game through Epic's official launcher and approve its authorization prompt. Epic's installer owns the EAC files and services, and will start the service when a game needs it.

You can check Epic's service status with:

```bash
systemctl status easyanticheat_eos.socket
journalctl -u easyanticheat_eos.service
```

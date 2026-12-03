# Reversible EAC migration and hardware validation

The new boot module uses native systemd-boot. It does **not** take over an
existing Limine plus dedicated EAC entry in place. The separate Epic service
module can be used without migrating the boot chain.

## 1. Prepare without deploying

1. Boot the known-good setup and record which entry actually booted and which
   entries the firmware will try (`efibootmgr -v`, read-only). Check that you
   can still select both the normal rescue entry and the old EAC entry. Do not
   assume the first entry in `BootOrder` is the one currently running.
2. Save your current configuration and `flake.lock`, a backup of the existing
   ESP and a record of the active generations. Record both normal and EAC
   Nix store targets and what keeps them rooted. Do not remove those roots,
   prune old boot files or run garbage collection during migration.
3. Keep your original configuration checkout and existing ESP untouched. For
   the full boot test, prepare a **separate test installation**, preferably on
   a spare drive with its own root and ESP. Do not share writable system or
   Epic state with the old installation. If no spare ESP is available, stop
   at build/VM validation; available space on the existing ESP is not enough
   reason to reuse it.

In the test configuration only, replace the old `native-eac` input, module and
overlay with the new ones. Remove the old specialization/deploy options and
the normal kernel, NVIDIA package and Limine overrides that would conflict
with the dedicated EAC example. Keep the hardware and desktop settings that
apply to the test installation, its own mount points, and the same Secure
Boot trust database. For an RTX 5080, select `hardware.nvidia.open = true;`
and leave `hardware.nvidia.package` unset.

Run `nixos-rebuild build --flake .#<test-host>` from the candidate checkout.
Check the result's `boot.json`, `kernel` and `initrd` before installing. The
BootSpec must point at the candidate `init` and include the EAC kernel
parameters. This build must not install anything on the ESP.

## 2. Test the dedicated installation only after approval

- On the test system set `boot.loader.efi.canTouchEfiVariables = false;`.
  Confirm that the installer's target root and ESP are on the test drive
  (use `lsblk` and `findmnt` before agreeing to any write). The installer
  still writes the fallback loader on the **target ESP**; if it is the old
  ESP, stop. Do not change `BootOrder`, replace keys, or re-sign files.
- If the old EAC entry already works with the official CachyOS CA, do not
  enroll it again. If the CA is missing or has changed, stop and review the
  official enrollment procedure separately.
- Select the test drive once from the firmware boot menu. Before opening
  Fortnite on an RTX 5080, verify (use `mokutil` from nixpkgs if it is not
  already installed):

  ```sh
  readlink -f /run/booted-system
  uname -r
  mokutil --sb-state
  nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
  modinfo -F version nvidia
  cat /sys/kernel/security/lockdown /sys/kernel/security/lsm
  cat /sys/module/module/parameters/sig_enforce
  sysctl kernel.kexec_load_disabled
  systemd-analyze has-tpm2
  sudo journalctl -k -b -g 'AMD-Vi|DMAR|IOMMU'
  ls /sys/kernel/iommu_groups
  bootctl status
  ```

  Expect the test generation, `7.3.5-2-cachyos-eac`, Secure Boot enabled and
  `620.73.04` from both NVIDIA commands. Check `[integrity]`, the `bpf` LSM,
  signature enforcement `Y`, and kexec disabled (`1`). Confirm TPM 2.0 and
  active IOMMU in the running system, not just the requested kernel flags.
  In `bootctl status`, confirm the loader's ESP partition ID is that of the
  test drive, not the normal bootloader's ESP or the old entry.

- Use the official Epic installer and approve its normal authorization prompt.
  Check that `easyanticheat_eos.socket` is listening, enter the Fortnite lobby
  **and play a protected match**, then quit. Check the service journal for a
  normal session and shutdown; an inactive service outside a game is expected.
  A successful boot, a listening socket or a lobby screenshot alone is not a
  hardware pass.

## 3. Roll back or sign off

If anything fails, stop the test and select the original EAC or rescue entry
from the firmware menu. The separate drive can be removed once the computer is
off. Confirm the original system still boots before making any more changes.
Do not install an incompatible NVIDIA version to try to recover.

Before publishing, record the tested commit, running kernel, NVIDIA version,
boot path and protected-match result. Verify a return to the original boot
entry and leave its configuration and roots intact. Publish only the validated
commits with their existing history and credits.

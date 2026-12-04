{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.services.epic-eac.enable = lib.mkEnableOption ''
    NixOS compatibility for the official Epic Easy Anti-Cheat installer and service
  '';

  config = lib.mkIf config.services.epic-eac.enable {
    programs.nix-ld.enable = lib.mkDefault true;
    security.polkit = {
      enable = lib.mkDefault true;
      enablePkexecWrapper = lib.mkDefault true;
    };

    assertions = [
      {
        assertion =
          pkgs.stdenv.hostPlatform.system == "x86_64-linux"
          && pkgs.stdenv.hostPlatform.libc == "glibc"
          && !config.boot.isContainer;
        message = "services.epic-eac requires x86_64 NixOS with glibc outside a container.";
      }
      {
        assertion = config.programs.nix-ld.enable;
        message = "services.epic-eac requires programs.nix-ld.enable for Epic's unmodified Linux binaries.";
      }
      {
        assertion = config.security.polkit.enable && config.security.wrappers.pkexec.enable;
        message = "services.epic-eac requires polkit and its standard pkexec wrapper for Epic's installation prompt.";
      }
    ];

    # Epic owns the executable, service, socket and sockets.target drop-in.
    # Prepare their parent directories without creating or replacing any unit.
    systemd.tmpfiles.rules = [
      "d /usr/local/bin 0755 root root -"
      "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
    ];
  };
}

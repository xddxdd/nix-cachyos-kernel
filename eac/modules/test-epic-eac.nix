repo:
let
  f = builtins.getFlake repo;
  pkgs = f.inputs.nixpkgs.legacyPackages.x86_64-linux;
in
pkgs.testers.runNixOSTest {
  name = "epic-eac-compatibility";
  nodes.machine = {
    imports = [ f.nixosModules.epic-eac ];
    services.epic-eac.enable = true;
    system.switch.enable = true;
    environment.systemPackages = [ pkgs.socat ];
  };
  testScript = ''
    machine.start(allow_reboot=True)
    machine.wait_for_unit("multi-user.target")
    machine.succeed("test -d /usr/local/bin && test -d /usr/lib/systemd/system/sockets.target.d && test -x /lib64/ld-linux-x86-64.so.2 && test -u /run/wrappers/bin/pkexec")
    machine.succeed(r"""
      set -eu
      u=/usr/lib/systemd/system
      cat > "$u/epic-fixture.socket" <<'EOF'
    [Socket]
    ListenStream=/run/epic-fixture.sock
    Accept=yes
    EOF
      cat > "$u/epic-fixture@.service" <<'EOF'
    [Service]
    ExecStart=${pkgs.coreutils}/bin/cat
    StandardInput=socket
    StandardOutput=append:/run/epic-fixture.received
    EOF
      printf '[Unit]\nWants=epic-fixture.socket\n' > "$u/sockets.target.d/epic-fixture.conf"
      touch /usr/local/bin/epic-fixture
      systemctl daemon-reload
      systemctl start epic-fixture.socket
    """)
    machine.succeed("test ! -e /run/epic-fixture.received && printf 'first\n' | socat - UNIX-CONNECT:/run/epic-fixture.sock")
    machine.wait_until_succeeds("grep -Fx first /run/epic-fixture.received")
    machine.succeed("sha256sum /usr/lib/systemd/system/epic-fixture* /usr/lib/systemd/system/sockets.target.d/epic-fixture.conf /usr/local/bin/epic-fixture > /root/fixture.sha256")
    machine.succeed("/run/current-system/bin/switch-to-configuration test")
    machine.succeed("systemd-tmpfiles --create --prefix=/usr")
    machine.succeed("sha256sum --check /root/fixture.sha256")
    machine.reboot()
    machine.wait_for_unit("epic-fixture.socket")
    machine.succeed("sha256sum --check /root/fixture.sha256 && test ! -e /run/epic-fixture.received && printf 'second\n' | socat - UNIX-CONNECT:/run/epic-fixture.sock")
    machine.wait_until_succeeds("grep -Fx second /run/epic-fixture.received")
  '';
}

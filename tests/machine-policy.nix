{ pkgs, inputs }:
pkgs.testers.runNixOSTest {
  name = "machine-policy";
  node.specialArgs = { inherit inputs; };
  nodes = {
    machine = {
      imports = [
        inputs.home-manager.nixosModules.home-manager
        ../base/home.nix
        ../base/network.nix
        ../base/users.nix
        ../roles/laptop.nix
        ../users/guest.nix
      ];
      # Exercise the family administrator's declared memberships without
      # pulling desktop applications and personal networks into the guest.
      users.users.jsm = {
        inherit (inputs.self.nixosConfigurations.family.config.users.users.jsm)
          isNormalUser
          extraGroups
          ;
      };
      # The VM driver normally gives root an empty password for console login.
      users.users.root.hashedPasswordFile = null;
      programs.zsh.enable = true;
      home-manager.users.guest.programs.git = {
        inherit (inputs.self.nixosConfigurations.family.config.home-manager.users.guest.programs.git)
          enable
          settings
          ;
      };
    };

    peer = {
      imports = [ ../base/network.nix ];
      services.openssh.openFirewall = true;
    };
  };

  testScript = ''
    start_all()
    for node in (machine, peer):
        node.wait_for_unit("multi-user.target")
        node.wait_for_open_port(22)

    with subtest("Administrator, guest and root account policy"):
        machine.succeed("id -nG jsm | tr ' ' '\\n' | grep -Fx wheel")
        machine.succeed("id -nG guest | tr ' ' '\\n' | grep -Fx networkmanager")
        machine.fail("id -nG guest | tr ' ' '\\n' | grep -Ex 'wheel|docker|podman|libvirtd'")
        machine.fail("runuser -u guest -- /run/wrappers/bin/sudo -n true")
        for user in ("root", "guest"):
            machine.succeed(f"passwd -S {user} | grep ' L '")

    with subtest("SSH listens on both machines and only the opted-in port is reachable"):
        machine.succeed("ping -c 1 peer")
        peer.succeed("ping -c 1 machine")
        machine.succeed("ssh-keyscan -T 5 -t ed25519 peer")
        peer.fail("ssh-keyscan -T 5 -t ed25519 machine")
        for setting in ("permitrootlogin no", "passwordauthentication no",
                        "authenticationmethods publickey", "allowgroups wheel"):
            machine.succeed(f"sshd -T | grep -Fxi '{setting}'")

    with subtest("Laptop power service answers over D-Bus"):
        machine.succeed("busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery")
        machine.wait_for_unit("upower.service")

    with subtest("Home Manager activated the guest's shared profile"):
        machine.wait_for_unit("home-manager-guest.service")
        machine.succeed("runuser -l guest -c 'git config --global --get init.defaultBranch' | grep -Fx main")
        machine.succeed("runuser -l guest -c 'git config --global --bool pull.rebase' | grep -Fx true")
  '';
}

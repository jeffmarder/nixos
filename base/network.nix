# NetworkManager, DNS, firewall, mDNS, SSH.
{ config, lib, ... }:
{
  networking = {
    networkmanager = {
      enable = true;
      dns = "systemd-resolved";
    };
    firewall.enable = true; # deny inbound by default; roles and hosts open ports
    nftables.enable = true;
  };

  services.resolved.enable = true;

  # .local name resolution (printers, other machines)
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = lib.mkDefault true;
  };

  services.openssh = {
    enable = true;
    # sshd always runs (sops-nix decrypts with its host key), but the port
    # stays closed unless a host opens it (fwdesktop, vm).
    openFirewall = lib.mkDefault false;
    settings = {
      AllowGroups = [ "wheel" ]; # admins only
      AuthenticationMethods = "publickey"; # keys only: no passwords, no PAM prompts
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      MaxAuthTries = 3;
      LoginGraceTime = 30;
    };
    # No RSA host key: Ed25519, plus the post-quantum hybrid.
    hostKeys = [
      {
        type = "ed25519";
        path = "/etc/ssh/ssh_host_ed25519_key";
      }
      {
        type = "mldsa44-ed25519";
        path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
      }
    ];
  };

  # Where the SSH port is open: ban addresses that keep failing to log in
  # (NixOS's sshd jail, 3 tries; bans grow for repeat offenders). Never my
  # own machines on NetBird (100.64.0.0/10), so I can't lock myself out.
  services.fail2ban = lib.mkIf config.services.openssh.openFirewall {
    enable = true;
    ignoreIP = [ "100.64.0.0/10" ];
    bantime-increment.enable = true;
  };
}

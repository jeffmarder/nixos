# NetworkManager, DNS, firewall, mDNS, SSH.
{ lib, ... }:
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
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
}

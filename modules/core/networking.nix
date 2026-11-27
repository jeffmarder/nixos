# Networking, DNS, firewall, mDNS. Replaces ufw on Arch.
{
  flake.modules.nixos.core =
    { lib, ... }:
    {
      networking = {
        networkmanager = {
          enable = true;
          dns = "systemd-resolved";
        };
        firewall.enable = true; # deny inbound by default; open ports per feature/host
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
        # Laptop: sshd runs (sops-nix uses its host key) but the port stays closed.
        # Desktop and VM open it in their host files.
        openFirewall = lib.mkDefault false;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
        };
      };
    };
}

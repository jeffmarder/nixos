{ pkgs }:

pkgs.testers.runNixOSTest {
  name = "home-snapshot";
  nodes.machine = { pkgs, ... }: {
    boot.supportedFilesystems = [ "btrfs" ];
    environment.systemPackages = [ pkgs.btrfs-progs ];
    users.users.owner.isNormalUser = true;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    machine.succeed("truncate -s 512M /tmp/test.img && mkfs.btrfs /tmp/test.img")
    machine.succeed("mkdir -p /mnt/test && mount -o loop /tmp/test.img /mnt/test")
    machine.succeed("cd /mnt/test && btrfs subvolume create home && mkdir home/owner && chown owner home/owner")
    machine.succeed("runuser -u owner -- env HOME=/mnt/test/home/owner bash ${../modules/home-subvolumes.sh}")
    machine.succeed("cd /mnt/test/home/owner && mkdir .config && touch .config/keep")
    paths = ["VMs", ".local/share/libvirt/images", ".local/share/containers/storage"]
    for path in paths:
        machine.succeed(f"cd /mnt/test/home/owner && mkdir -p {path} && touch {path}/disk")

    machine.succeed("cd /mnt/test && btrfs subvolume snapshot -r home snapshot")
    machine.succeed("test -f /mnt/test/snapshot/owner/.config/keep")
    for path in paths:
        machine.succeed(f"test -f /mnt/test/home/owner/{path}/disk")
        machine.succeed(f"test ! -e /mnt/test/snapshot/owner/{path}/disk")
  '';
}

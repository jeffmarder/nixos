from datetime import timedelta

author.start(allow_reboot=True)
receiver.start(allow_reboot=True)
for guest in (author, receiver):
    guest.wait_for_unit("multi-user.target")
    guest.succeed("bootctl is-installed", "test -f /mnt/export/seed.bundle")
    # Some NixOS derivations prefer local builds. Import the runner's built
    # closures into the store before evaluating the guest's Git checkout.
    # Copying to the store creates neither a system generation nor a boot entry.
    guest.succeed("xargs -a /mnt/export/systems nix copy --from file:///mnt/export/cache",
                  timeout=timedelta(minutes=5))
    guest.fail("command -v hello")
author.succeed("mkdir -p /srv && git clone --bare /mnt/export/seed.bundle /srv/releases.git",
               "systemctl start fixture-git")
author.wait_for_open_port(9418)
author.succeed("git clone -b published git://author/releases.git /root/nixos",
               "git -C /root/nixos config user.email lab@example.invalid",
               "git -C /root/nixos config user.name Fixture",
               "git -C /root/nixos switch -c experiment")
receiver.succeed("git clone -b published git://author/releases.git /root/nixos", "echo unrelated >/root/nixos/untracked")
project = "cd /root/nixos && "
for guest in (author, receiver):
    guest.succeed("mkdir -p /root/.config && ln -s /root/nixos/config/zed /root/.config/zed", project + "just sync-zed")
with subtest("Review a writable preference before publishing"):
    author.succeed("""sed -i 's/"ui_font_size": 16/"ui_font_size": 18/' /root/.config/zed/settings.json""",
                   project + "echo y | just adopt zed")
with subtest("Install a package without Nix and try it on the author alone"):
    author.succeed(project + "just add hello role/dev")
    author.succeed(project + "echo y | just try", timeout=timedelta(minutes=15))
    author.succeed("hello")
    receiver.fail("command -v hello")
with subtest("Publish the committed experiment and validate both real host derivations"):
    author.succeed(project + "git add roles/dev.packages && git commit -m 'Share hello'")
    author.succeed(project + "echo y | just publish receiver", timeout=timedelta(minutes=15))
    sha = author.succeed(project + "git rev-parse HEAD").strip()
    assert author.succeed("git --git-dir=/srv/releases.git rev-parse published").strip() == sha
with subtest("Independent consumer adopts on reboot while preserving its checkout"):
    receiver.succeed("systemctl start auto-upgrade", timeout=timedelta(minutes=15))
    receiver.fail("command -v hello")
    assert receiver.succeed("cat /var/lib/auto-upgrade/published-revision").strip() == sha
    receiver.succeed("test -f /root/nixos/untracked", "test ! -s /root/nixos/roles/dev.packages")
    receiver.reboot()
    receiver.wait_for_unit("multi-user.target")
    receiver.succeed("hello", "bootctl is-installed", project + "just sync-zed",
                     """grep -F '"ui_font_size": 18' /root/.config/zed/settings.json""")
with subtest("Installer password entry enables a previously locked administrator"):
    receiver.succeed("passwd -S jsm | grep ' L '")
    receiver.succeed("mkdir -p /mnt/target && mount --bind / /mnt/target")
    receiver.succeed("printf '%s\\n' FixturePass698! FixturePass698! | nixos-enter --root /mnt/target -- /nix/var/nix/profiles/system/sw/bin/passwd jsm")
    receiver.succeed("passwd -S jsm | grep ' P '")
    receiver.succeed(
        "(sleep 2; echo 'FixturePass698!') | runuser -u nobody -- env SHELL=/run/current-system/sw/bin/bash "
        r"""script -qec '/run/wrappers/bin/su jsm -c "id -un"' /dev/null | tr -d '\r' | grep -Fx jsm"""
    )
with subtest("Rollback holds the rejected release through the next update"):
    receiver.succeed("systemctl start nixos-rollback")
    receiver.fail("command -v hello")
    receiver.succeed("systemctl start auto-upgrade")
    assert receiver.succeed("cat /var/lib/auto-upgrade/held-revision").strip() == sha
    receiver.succeed("test \"$(realpath /nix/var/nix/profiles/system)\" = \"$(realpath /run/current-system)\"")

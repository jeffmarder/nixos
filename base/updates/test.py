import json

machine.start(allow_reboot=True)
machine.wait_for_unit("multi-user.target")
machine.succeed("bootctl is-installed", "bash /etc/fixture/setup.sh")

def read(command):
    return machine.succeed(command).strip()

profile = "/nix/var/nix/profiles/system"
initial = read("realpath /run/current-system")
published = read("realpath /run/current-system/specialisation/published")
experiment = read("realpath /run/current-system/specialisation/experiment")
boot_id = read("cat /proc/sys/kernel/random/boot_id")
assert len({initial, published, experiment}) == 3
checkout = "cd /root/nixos && "
dirty = read(checkout + "git diff --binary")
revision = read("git -C /srv/updates/release rev-parse HEAD")

with subtest("Nightly uses the published commit and its original locked input"):
    machine.succeed("systemctl start auto-upgrade")
    assert read("realpath " + profile) == published
    assert read("realpath /run/current-system") == initial
    assert read("cat /var/lib/auto-upgrade/published-revision") == revision
    assert read(checkout + "git diff --binary") == dirty
    assert read(checkout + "git rev-parse HEAD") == revision

with subtest("Inventory separates the edited checkout, running system and queued system"):
    state = json.loads(read(checkout + "just show --json"))
    assert state["declared"]["Mode"] == ["experiment"]
    assert state["runtime"] == {"running": initial, "nextBoot": published}

with subtest("A failed build preserves the queued generation and boot entry"):
    generation = read("readlink " + profile)
    entries = read("sha256sum /boot/loader/entries/*.conf /boot/loader/loader.conf")
    machine.succeed("cd /srv/updates/release && printf broken > mode && git commit -qam broken")
    machine.fail("systemctl start auto-upgrade")
    machine.succeed("grep -F deliberate-build-failure /var/lib/auto-upgrade/last-build.log")
    assert read("readlink " + profile) == generation
    assert read("sha256sum /boot/loader/entries/*.conf /boot/loader/loader.conf") == entries
    assert read("realpath /run/current-system") == initial
    assert read("cat /var/lib/auto-upgrade/published-revision") == revision

with subtest("A release without a committed lockfile cannot be staged"):
    machine.succeed("cd /srv/updates/release && git rm -q flake.lock && git commit -qm missing-lock")
    machine.fail("systemctl start auto-upgrade")
    machine.succeed("grep -F 'has no flake.lock' /var/lib/auto-upgrade/last-build.log")
    assert read("readlink " + profile) == generation
    assert read(checkout + "git diff --binary") == dirty


def preview(action, target):
    machine.succeed("mkfifo /tmp/approval")
    # Open the FIFO read/write so the recipe can print the preview before
    # the driver opens its end. Change the checkout at the approval prompt.
    machine.succeed(
        f"( {checkout} just {action} 0<>/tmp/approval > /tmp/preview 2>&1; "
        "echo $? > /tmp/result ) </dev/null >/tmp/launcher 2>&1 &"
    )
    machine.wait_until_succeeds("grep -q '^Preview: ' /tmp/preview || test -f /tmp/result")
    machine.succeed(f"grep -Fx 'Preview: {target}' /tmp/preview",
                    "printf broken >/root/nixos/mode", "echo y > /tmp/approval")
    machine.wait_until_succeeds("test -e /tmp/result")
    machine.succeed("cat /tmp/preview; test \"$(cat /tmp/result)\" = 0")
    machine.succeed("rm /tmp/approval /tmp/preview /tmp/result")

with subtest("Try pins the preview and the actual timer defers"):
    preview("try", experiment)
    assert read("realpath /run/current-system") == experiment
    assert read("realpath /run/nixos-trial/before") == initial
    machine.succeed("mkdir -p /run/systemd/system/auto-upgrade.timer.d",
                    "printf '[Timer]\\nOnCalendar=\\nOnActiveSec=1s\\nAccuracySec=1s\\nRandomizedDelaySec=0\\n' >/run/systemd/system/auto-upgrade.timer.d/test.conf",
                    "systemctl daemon-reload && systemctl restart auto-upgrade.timer")
    machine.wait_until_succeeds("journalctl -u auto-upgrade -b | grep -F 'Deferring the published update'")
    machine.succeed("systemctl stop auto-upgrade.timer", "systemctl start nixos-revert")
    assert read("realpath /run/current-system") == initial
    assert read("readlink " + profile) == generation
    assert read("sha256sum /boot/loader/entries/*.conf /boot/loader/loader.conf") == entries

with subtest("Firmware boots the queued published system after Revert"):
    machine.reboot()
    machine.wait_for_unit("multi-user.target")
    assert read("cat /proc/sys/kernel/random/boot_id") != boot_id
    assert read("realpath /run/booted-system") == published
    assert read("cat /etc/intent") == "published"
    machine.succeed("test ! -e /run/nixos-trial/before", "bootctl is-installed")

with subtest("Switch keeps exactly the tried system despite another edit"):
    machine.succeed("systemctl start fixture-git", "printf experiment >/root/nixos/mode")
    preview("try", experiment)
    preview("switch", experiment)
    assert read("realpath " + profile) == experiment
    assert read("realpath /run/current-system") == experiment
    machine.succeed("test ! -e /run/nixos-trial/before")


with subtest("Switch from a checkout also uses the preview after a concurrent edit"):
    machine.succeed("printf release >/root/nixos/mode")
    preview("switch", published)
    assert read("realpath " + profile) == published
    assert read("realpath /run/current-system") == published

with subtest("Rollback restores the previous generation and a repaired release stages"):
    machine.succeed("systemctl start nixos-rollback")
    assert read("realpath /run/current-system") == experiment
    assert read("realpath " + profile) == experiment
    machine.succeed(
        f"cd /srv/updates/release && git checkout {revision} -- flake.lock mode && git commit -qm repaired"
    )
    repaired = read("git -C /srv/updates/release rev-parse HEAD")
    machine.succeed("systemctl start auto-upgrade")
    assert read("cat /var/lib/auto-upgrade/published-revision") == repaired
    assert read("realpath " + profile) == published
    assert read("realpath /run/current-system") == experiment

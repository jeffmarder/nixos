# Writable Plasma experiments

The [animation patch](animation.patch) is the entire result of the first
experiment. It works on the original commit without the Playground module,
the CLI or a copy of the trial home. The [scrolling patch](scrolling.patch)
is a separate, **synthetic** promotion test. Neither has been applied to
the normal checkout.

## What ran

The source was `9409bebc221c0aa5fc4056306b71f6d0845e5e51`. The SHA-256 of
`flake.lock` was `6ac838b7be68a8abbac24936b89b5711eeb558c0e56ec97d9bb1e465faa90308`.
The guest ran Plasma 6.8.4 with the repository's VM configuration and
[these lab overrides](guest.nix). Each direct kernel boot used its NixOS
toplevel as the generation. There was no installed bootloader in this test.

| Boot or action | Native AnimationDurationFactor | Other observations |
| --- | --- | --- |
| First attempt | No valid baseline | Home Manager could see the store but lacked its registration. The fixture now loads the activation closure in the guest. |
| Normal, empty disk | 0.75 | User-owned regular kdeglobals, mode 0644, one link. Home was 0700 and .config was 0755. No store link. |
| Copy after shutdown, normal management | 0.75 → 0.5 | One step toward Instant in System Settings. Logout and automatic login retained 0.5. |
| Same copy, normal reboot | 0.75 | Another edit to 0.5 followed by restarting Home Manager also restored 0.75. |
| Same copy, writable | 0.75 → 0.5 → 0.75 → 0.5 | GUI reversal matched the starting number. Reactivation kept 0.5 and restored an unrelated TerminalApplication from synthetic to kitty. |
| Writable reboot | 0.5 | Home Manager active and Plasma running. |
| Fresh disk, normal management, only animation.patch | 0.5 | Quick Settings showed the same slider position one step closer to Instant. No trial files. |
| Original with temporary QEMU overlay after removing the trial disk | 0.75 | Original SHA-256 matched before and after. |

The comparison used KDE's native reader and the visible slider position.
It did not measure frame timing. An attempted KWin script probe failed
because `animationTime` was undefined. The pinned Plasma Manager schedules
`configure-plasma` after Home Manager's write boundary. Its writer skips a
`persistent` key, even on an empty home. The copied disk already had the
seed. The private-home version writes the normal evaluated values once
before this action. Its new kdeglobals was mode 0600. Other keys remain
managed. Missing or malformed keys stop review.

The original Plasma check failed on the successful replay because it
asserted the old number. The revised checks verify consistent managed
numeric values, compare the two laptop implementations with the preference
and exercise an explicit false override. Promotion also verifies the exact
selected values against the evaluated native outputs.

## Repeat the disk proof

Use a rootless KVM machine with Nix, Git, QEMU with GTK, GNU coreutils and
Btrfs tools. Start in this repository. Use a new private directory each
time. The guest has no network and reads the host Nix store through
read-only 9p. Use only trusted code. The guest's second serial port is a
root shell connected to private FIFOs in this directory. Never import this
fixture into a real system.

```sh
lab=$(mktemp -d)
git clone --no-hardlinks . "$lab/source"
git -C "$lab/source" checkout --detach 9409beb
cp tests/playground/{*.sh,*.nix,animation.patch} experiments/{playground.nix,experiment.py} "$lab/"
cd "$lab"
export LAB_DISPLAY=gtk
bash build.sh normal
bash build.sh writable
bash boot.sh normal original first
```

Wait for the panel and Home Manager. In the guest run the following in a
terminal before and after each change. Use Quick Settings → Animation
speed and Apply. Shut down the guest cleanly between commands that boot it.

```sh
systemctl is-active "home-manager-$USER.service"
stat -c '%F %U %a %h %n' "$HOME" "$HOME/.config" "$HOME/.config/kdeglobals"
kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor
```

On the host, run these in order. On the managed copy edit, log out,
log in and read again. On the next boot edit again and use the guest
activation command below. On the writable copy try the
change, reversal and change again. Leave the final value at 0.5.

```sh
sha256sum original.raw > original.sha256
cp --reflink=auto --sparse=always original.raw trial.raw
bash boot.sh normal trial managed
bash boot.sh normal trial reboot
bash boot.sh writable trial play
bash boot.sh writable trial again
git -C source worktree add --detach "$PWD/replay" HEAD
git -C replay apply ../animation.patch
bash build.sh replay
bash boot.sh replay fresh replayed
sha256sum -c original.sha256
bash boot.sh normal original restored
sha256sum -c original.sha256
```

During the `reboot` run only, from another host terminal in the lab
directory, this requests **guest** activation. The second command shows
the guest response.

```sh
echo 'systemctl restart home-manager-tester.service && echo activated' > reboot/cmd.in
tail reboot/reply
```

The first original boot creates the raw Btrfs image. Later original boots
use QEMU snapshot mode. Keep the patch outside the lab before removing
disposable images. The harness does not mount a guest image on the host.

## Isolation rehearsal

A second copy of the synthetic normal disk was used for this test. The
guest's root is a single Btrfs filesystem, without the installed LUKS or
Snapper layout. Its initial subvolume list included srv, var/lib/portables,
var/lib/machines and var/tmp. Prepare the empty nested subvolume **only
inside the lab guest**. Run the following in the lab directory.

```sh
cp --reflink=auto --sparse=always original.raw isolated.raw
bash build.sh private
bash boot.sh normal isolated prepare
```

From a second terminal in the same lab while the guest is up, after login,
send the following to the private guest console. Check the reply, then
shut down normally.

```sh
echo 'mkdir /@home && btrfs subvolume create /@home/.playground && chmod 755 /@home/.playground && touch /home/tester/normal-only' > prepare/cmd.in
tail prepare/reply
```

Boot with `bash boot.sh private isolated private1`. Check
`findmnt -no FSROOT /home`, absence of the normal marker and the result of
`experiment diff`. Make a trial-only marker and an edit. Shut down, repeat
with a new log directory, then boot `bash boot.sh normal isolated back`.
Use `bash boot.sh private missing stopped` on an empty disk to test failure.
The headless monitor accepts `echo quit > stopped/mon.in` in the lab.

Observed in the isolated guest:

- The initrd mounted `/@home/.playground` at /home. The same account got a
  fresh home and 0.75. Its normal marker was absent. An interrupted
  shutdown while Disk Manager was stopping left the trial marker and 0.5
  intact on reboot. A subsequent clean shutdown and normal boot showed
  0.75 and only the normal marker. With no subvolume, /sysroot/home failed
  to mount and the initrd entered emergency mode before activation.
- The user service recorded 0.75 after Plasma startup. The idle diff was
  empty. A request made before capture finished initially caused a missing
  file error. The CLI now reports that the baseline is unavailable.
- GIMP was already in the normal profile. Adding it records the request and
  offers no redundant edit. GNU ed was absent from the normal PATH. The
  trial command linked the pinned binary in the private home and ran GNU
  ed 1.22.6. Its store path is present in the trial closure from build time.
  Promotion and discard refused to run in the trial. A normal guest
  still lacked ed. A synthetic four-part Libinput group written by
  kwriteconfig6 was read as a typed false alongside animation 0.75.
- In a fresh guest, the controller's resource function ran in a private
  mount namespace with a real @home Btrfs subvolume. Creation, repeat
  creation, refusal while bind-mounted and deletion after unmount all
  succeeded. The normal synthetic kdeglobals remained at 0.75. This test
  ran as guest root. It did not exercise interactive sudo from a normal
  user or boot via systemd-boot.
- A synthetic review combined both settings and both package requests.
  Selecting only scrolling changed one line. Both laptop outputs became
  false. Neither other device gained touchpad settings. The animation-only
  export matched the earlier clean replay patch byte for byte.

## Scope of the prototype

The opt-in Framework experiments generation adds a **playground** entry.
The following is the intended sequence for an installed rehearsal system.
The physical laptop, boot menu and privileged lifecycle have **not** been
tested end to end. Do not use a personal installation as the first test.

1. From the normal boot of the matching experiments generation and a clean
   repository, `nix run .#experiment -- create playground` records the
   revision, lock hash, native outputs, device, desktop and generation.
   The controller uses sudo for Btrfs operations under the root-owned
   normal /home. It records the subvolume UUID and uses a private staging
   name so interrupted setup can be retried.
2. Choose Playground at boot. Wait for `experiment diff` to show the
   baseline before editing. Run `experiment add ed`, `experiment add gimp`
   or `experiment diff` inside the trial. Only the two named packages are
   supported. New kernels and desktops still need system builds.
3. Return to normal boot. Run `nix run .#experiment -- diff`, then
   `nix run .#experiment -- promote`. Approve each scope separately.
   Skipping leaves the edit in the trial. There is no device-specific
   scrolling edit. A changed revision, lock or tracked checkout blocks
   promotion pending reconciliation. Review worktrees and patches live
   under `~/.local/state/nixos-playground/exports`. No switch or commit runs.
4. `nix run .#experiment -- discard` asks before deleting the entire
   identified private subvolume. It leaves exports and boot entries alone.
   A subsequent Playground boot needs another create. Recovery tests use
   simulated interruptions and substitutions. The disk rehearsal used manual setup.
   The separate resource test used the controller.

The installed layout has separate @home and @home-snapshots mounts. A
nested Btrfs subvolume is excluded from a parent snapshot. The trial omits
the snapshot mount and disables scheduled home snapshots. Existing VM and
container exclusions are unchanged. Listing the physical subvolume tree
was denied without privileges. Confirm it on an installed disposable
rehearsal before relying on the layout.

The private home shares the system, UID and hardware. It is not a security
sandbox. No documents, browser state, credentials or keyrings are copied.
Keep personal data and sync clients out. Any future explicitly shared
documents would survive discard. Other desktop settings and package
dependencies are outside capture. The remaining physical test is to turn
off natural scrolling in System Settings, confirm the actual touchpad group,
and compare the reviewed result to the synthetic patch before applying it.

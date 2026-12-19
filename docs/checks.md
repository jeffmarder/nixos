# Checks

Run the local shell tests from the repository root.

```sh
bash tests/display.sh
bash tests/home-subvolumes.sh
bash tests/wait-for-repo.sh
```

Use an x86-64 Linux test environment with Git and Nix flakes enabled.
Add new source files to Git before evaluating. Keep credentials, private
identifiers and build links out of Git.

```sh
nix flake check --no-build
nix build --no-link .#checks.x86_64-linux.desktop-entries
nix build --no-link .#checks.x86_64-linux.preferences
nix build --no-link .#checks.x86_64-linux.workflows
nix build --no-link .#checks.x86_64-linux.local-inference
nix build --no-link .#checks.x86_64-linux.laptop
nix build --no-link .#checks.x86_64-linux.touchpad
nix eval --json .#nixosConfigurations.vm.config.my
nix eval --json .#nixosConfigurations.fw13.config.my
nix eval --json .#nixosConfigurations.fwdesktop.config.my
nix build --no-link .#checks.x86_64-linux.boot
nix build --no-link .#checks.x86_64-linux.browser-defaults
nix build --no-link .#checks.x86_64-linux.gnome
nix build --no-link .#checks.x86_64-linux.display-scale
nix build --no-link .#checks.x86_64-linux.secrets
nix build --no-link .#nixosConfigurations.fw13.config.system.build.toplevel
nix build --no-link .#nixosConfigurations.fwdesktop.config.system.build.toplevel
```

The [checks](../tests/default.nix) also cover a desktop with a touchpad and
a battery-powered device without a touchpad or backlight control.
Run the full suite with `nix flake check`. To run the VM checks individually
on a KVM-capable builder, use

```sh
nix build --no-link -L .#checks.x86_64-linux.home-snapshot
nix build --no-link -L .#checks.x86_64-linux.install
```

The [installation test](../tests/install.nix) uses Disko to format a disposable
disk and boot the installed system under UEFI. It checks LUKS, Btrfs mounts,
Home Manager activation, the snapshot timer and all three snapshot exclusions.
It uses a public test key, a shared Nix store and a text-mode boot. The
[manual rehearsal](install.md#install-in-a-vm) also covers the passphrase prompt,
installer commands and graphical login.

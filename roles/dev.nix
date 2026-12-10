# Software development: editors, toolchains, containers, VMs.
#
# Per-project tools belong in the project's own flake devShell, loaded by
# direnv (`use flake` in .envrc); see README "Dev projects". Libraries and
# headers (the Fedora -devel packages) go there too, not here.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Admins only: the libvirtd group is root-equivalent (a VM can be given
  # any host disk).
  admins = lib.attrNames (
    lib.filterAttrs (_: u: u.isNormalUser && lib.elem "wheel" u.extraGroups) config.users.users
  );
in
{
  # ---- Editors and tools --------------------------------------------------------

  environment.systemPackages = with pkgs; [
    # GUI editors and IDEs manage their own settings; Nix only installs them.
    zed-editor # settings: config/zed (writable, below)
    kdePackages.kate
    # JetBrains IDEs straight from nixpkgs (no Toolbox): updated with the
    # system, settings/plugins in ~/.config/JetBrains/<IDE><version> as usual.
    jetbrains.idea
    jetbrains.pycharm
    jetbrains.datagrip

    # Neovim and what LazyVim shells out to (its config: config/nvim, below)
    neovim
    gcc
    gnumake
    tree-sitter
    nodejs
    lua-language-server
    stylua

    # Global dev tools
    uv
    pnpm
    clojure
    babashka
    godot

    # Containers
    podman-compose
    distrobox # other distros' userlands as containers, integrated with the desktop
    skopeo # inspect and copy container images without pulling them
  ];

  home-manager.sharedModules = [
    {
      # VSCodium replaces Arch's `code` (Code - OSS); same ~/.vscode-oss
      # extensions dir. Personal settings go in the user's file
      # (programs.vscodium.profiles.default.userSettings; mine:
      # users/jsm/apps.nix).
      programs.vscodium.enable = true;

      my.mutableConfig.zed = "config/zed";

      # Neovim + LazyVim: Nix provides Neovim and the tools LazyVim shells out
      # to (above); the Lua config stays Lua, in config/nvim, writable
      # (lazy-lock.json updates). Mason's prebuilt LSPs run thanks to nix-ld
      # (below).
      my.mutableConfig.nvim = "config/nvim";

      # Helix, from ~/.dotfiles/helix. Colors: base/theme.nix.
      programs.helix = {
        enable = true;
        extraPackages = with pkgs; [
          nixd
          nixfmt
          bash-language-server
          marksman
        ];
        settings.editor = {
          line-number = "relative";
          auto-save = {
            focus-lost = true;
            after-delay = {
              enable = true;
              timeout = 300000;
            };
          };
          statusline = {
            left = [
              "mode"
              "spinner"
              "version-control"
              "spacer"
              "separator"
              "file-name"
              "read-only-indicator"
              "file-modification-indicator"
            ];
            center = [ ];
            right = [
              "diagnostics"
              "workspace-diagnostics"
              "position"
              "total-line-numbers"
              "position-percentage"
              "file-encoding"
              "file-line-ending"
              "file-type"
              "register"
              "selections"
            ];
            separator = "│";
          };
        };
      };

      # GitHub CLI. `gh auth login` once per machine; git then uses that login
      # for github.com over HTTPS (credential helper), so push/pull just work.
      programs.gh = {
        enable = true;
        gitCredentialHelper.enable = true;
        settings.git_protocol = "https";
      };

      programs.mise = {
        enable = true;
        enableZshIntegration = true;
      };
    }
  ];

  # Prebuilt Linux binaries run as on any distro (Mason LSPs, uv-managed
  # Pythons, mise downloads, release tarballs); without it they fail with
  # "No such file or directory" on ld-linux.
  programs.nix-ld.enable = true;

  # ---- Containers -------------------------------------------------------------

  # Rootless podman, with a `docker` alias for tools that expect it. Nobody
  # joins the `podman` group: rootless needs no group (Docker API tools use
  # $XDG_RUNTIME_DIR/podman/podman.sock), and the group opens root's podman
  # socket, which is root without a password.
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    defaultNetwork.settings.dns_enabled = true;
  };

  # Rootless podman keeps images per user, which podman's own autoPrune
  # (root only) never sees. Weekly, each user drops dangling images (old
  # layers left behind by rebuilds/pulls). Tagged images and containers stay.
  systemd.user.services.podman-image-prune = {
    description = "Remove dangling podman images";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.podman}/bin/podman image prune --force";
    };
  };
  systemd.user.timers.podman-image-prune = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
    };
  };

  # ---- Virtual machines -------------------------------------------------------

  # libvirt + virt-manager (where the `vm` host gets installed for testing).
  virtualisation.libvirtd = {
    enable = true;
    qemu.swtpm.enable = true; # TPM for Windows 11 / Secure Boot guests
  };
  programs.virt-manager.enable = true;
  users.groups.libvirtd.members = admins;
}

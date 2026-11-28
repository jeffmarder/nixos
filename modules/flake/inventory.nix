# `nix eval .#inventory.<host>`: a host's setup, computed from its real config.
#
# Answers "what is on this machine?" without reading every file: who has an
# account, the aspects it imports, every enabled NixOS service and program,
# every installed package, and the same for each person's Home Manager setup.
# Because it's derived from the evaluated config, it can't drift from reality.
# `just show`, `just compare` use it.
{ lib, config, ... }:
let
  # Names under an option tree (e.g. options.services) whose `.enable` is true.
  # Walks *options* (not config) to skip hidden aliases left by renamed modules.
  enabledIn =
    opts: cfg:
    lib.sort lib.lessThan (
      lib.filter (
        n:
        let
          o = opts.${n}.enable or null;
          r = builtins.tryEval (
            o != null && lib.isOption o && (o.visible or true) != false && cfg.${n}.enable == true
          );
        in
        r.success && r.value
      ) (lib.attrNames opts)
    );

  # Package names, minus Home Manager's internal placeholder packages.
  packageNames =
    ps:
    lib.sort lib.lessThan (
      lib.filter (n: !lib.hasPrefix "dummy-" n && !lib.hasPrefix "hm-" n) (
        lib.unique (map lib.getName ps)
      )
    );

  sorted = xs: lib.sort lib.lessThan (lib.unique xs);

  describe =
    system:
    let
      c = system.config;
      o = system.options;
      hmo = o.home-manager.users.type.getSubOptions [ ];
    in
    {
      host = c.networking.hostName;
      nixos = c.system.nixos.label;
      inherit (c.my) channel;
      kernel = c.boot.kernelPackages.kernel.version;
      aspects = sorted c.my.aspects;
      users = lib.mapAttrs (name: u: {
        inherit (u) fullName admin;
        groups = sorted c.users.users.${name}.extraGroups;
      }) c.my.users;
      system = {
        services = enabledIn o.services c.services;
        programs = enabledIn o.programs c.programs;
        virtualisation = enabledIn o.virtualisation c.virtualisation;
        hardware = enabledIn o.hardware c.hardware;
        flatpaks = sorted (map (p: p.appId) c.services.flatpak.packages);
        packages = packageNames c.environment.systemPackages;
      };
      home = lib.mapAttrs (_: hm: {
        aspects = sorted hm.my.aspects;
        programs = enabledIn hmo.programs hm.programs;
        services = enabledIn hmo.services hm.services;
        packages = packageNames hm.home.packages;
        mutableConfig = hm.my.mutableConfig;
      }) c.home-manager.users;
    };
  # Where does package `name` come from on this host? (`just has <pkg>`)
  # System packages report the file + aspect that added them (from the module
  # system's own bookkeeping); Home Manager reports which users have it.
  whereIs =
    system: name:
    let
      c = system.config;
      # Exact name, or a wrapped build of it (helix-wrapped, mpv-with-scripts).
      matches =
        p:
        let
          r = builtins.tryEval (
            let
              n = lib.getName p;
            in
            n == name || (p.pname or null) == name || n == "${name}-wrapped" || lib.hasPrefix "${name}-with-" n
          );
        in
        r.success && r.value;
      unwrap = v: if (v._type or null) == "order" then v.content else v;
      systemDefs = lib.filter (
        d: lib.any matches (lib.toList (unwrap d.value))
      ) system.options.environment.systemPackages.definitionsWithLocations;
    in
    {
      system = lib.unique (map (d: d.file) systemDefs);
      home = lib.attrNames (
        lib.filterAttrs (_: hm: lib.any matches hm.home.packages) c.home-manager.users
      );
      # Users with Home Manager's `programs.<name>` turned on.
      homePrograms = lib.attrNames (
        lib.filterAttrs (_: hm: (hm.programs.${name}.enable or false) == true) c.home-manager.users
      );
      flatpaks = lib.filter (id: lib.hasInfix (lib.toLower name) (lib.toLower id)) (
        map (p: p.appId) c.services.flatpak.packages
      );
    };
in
{
  flake.inventory = lib.mapAttrs (_: describe) config.flake.nixosConfigurations;
  flake.lib.whereIs = lib.mapAttrs (_: whereIs) config.flake.nixosConfigurations;
}

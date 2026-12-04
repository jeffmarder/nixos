# What is on each machine, as plain text, computed from its evaluated config
# (so it can't drift from reality). flake.nix exposes it as `inventory`:
#   just show fw13            everything on fw13
#   just compare fw13 vm      what differs between two machines
#   just has rewind           which machines have it, and which file adds it
{
  lib,
  hosts,
  src,
}:
let
  sorted = xs: lib.sort lib.lessThan (lib.unique xs);
  ok = r: r.success && r.value;

  # Names under an option tree (e.g. options.services) whose `.enable` is on.
  # Walks the *options*, to skip hidden aliases left by renamed modules.
  enabledIn =
    opts: cfg:
    sorted (
      lib.filter (
        n:
        ok (
          builtins.tryEval (
            let
              o = opts.${n}.enable or null;
            in
            o != null && lib.isOption o && (o.visible or true) != false && cfg.${n}.enable == true
          )
        )
      ) (lib.attrNames opts)
    );

  # Package names, minus Home Manager's internal placeholders.
  packageNames =
    ps:
    sorted (
      lib.filter (n: n != null && !lib.hasPrefix "dummy-" n && !lib.hasPrefix "hm-" n) (
        map (
          p:
          let
            r = builtins.tryEval (lib.getName p);
          in
          if r.success then r.value else null
        ) ps
      )
    );

  flatpakIds = c: map (p: p.appId or p) c.services.flatpak.packages;

  # "  Label (n): a, b, c" wrapped at 100 columns; nothing for an empty list.
  field =
    label: items:
    if items == [ ] then
      [ ]
    else
      let
        words = map (x: x + ",") (lib.init items) ++ [ (lib.last items) ];
        step =
          acc: w:
          let
            cur = lib.last acc;
          in
          if lib.stringLength cur + 1 + lib.stringLength w > 100 then
            acc ++ [ "      ${w}" ]
          else
            lib.init acc ++ [ "${cur} ${w}" ];
        count = lib.optionalString (lib.length items > 1) " (${toString (lib.length items)})";
      in
      lib.foldl' step [ "  ${label}${count}:" ] words;

  # A machine as sections: [ { label; items; } ]. `show` prints them wrapped,
  # `list` one item per line (for compare).
  sections =
    _name: system:
    let
      c = system.config;
      o = system.options;
      hmo = o.home-manager.users.type.getSubOptions [ ];
      fw = c.networking.firewall;
      ports =
        proto:
        map toString fw."allowed${proto}Ports"
        ++ lib.concatLists (
          lib.mapAttrsToList (i: v: map (p: "${toString p} (${i})") v."allowed${proto}Ports") fw.interfaces
        );
      section = label: items: { inherit label items; };
      person = user: hm: [
        (section "${user}: programs" (enabledIn hmo.programs hm.programs))
        (section "${user}: services" (enabledIn hmo.services hm.services))
        (section "${user}: packages" (packageNames hm.home.packages))
        (section "${user}: writable configs" (lib.attrNames (hm.my.mutableConfig or { })))
      ];
    in
    [
      (section "NixOS" [ c.system.nixos.label ])
      (section "Kernel" [ c.boot.kernelPackages.kernel.version ])
      (section "Disk" [
        "${c.my.disk.device}${lib.optionalString (!c.my.disk.encrypt) " (not encrypted)"}"
      ])
      (section "Accounts" (
        lib.mapAttrsToList (n: u: n + lib.optionalString (lib.elem "wheel" u.extraGroups) " (admin)") (
          lib.filterAttrs (_: u: u.isNormalUser) c.users.users
        )
      ))
      (section "Open TCP ports" (ports "TCP"))
      (section "Open UDP ports" (ports "UDP"))
      (section "Services" (enabledIn o.services c.services))
      (section "Programs" (enabledIn o.programs c.programs))
      (section "Hardware" (enabledIn o.hardware c.hardware))
      (section "Virtualisation" (enabledIn o.virtualisation c.virtualisation))
      (section "Flatpaks" (sorted (flatpakIds c)))
      (section "Packages (everyone)" (packageNames c.environment.systemPackages))
    ]
    ++ lib.concatLists (lib.mapAttrsToList person c.home-manager.users);

  show =
    name: system:
    lib.concatStringsSep "\n" (
      [ name ] ++ lib.concatMap (s: field s.label s.items) (sections name system)
    )
    + "\n";

  list =
    name: system:
    lib.concatMapStrings (s: lib.concatMapStrings (i: "${s.label}: ${i}\n") s.items) (
      sections name system
    );

  has =
    pkg:
    let
      # Exact name, or a wrapped build of it (helix-wrapped, mpv-with-scripts).
      matches =
        p:
        ok (
          builtins.tryEval (
            let
              n = lib.getName p;
            in
            n == pkg || (p.pname or null) == pkg || n == "${pkg}-wrapped" || lib.hasPrefix "${pkg}-with-" n
          )
        );
      unwrap = v: if (v._type or null) == "order" then v.content else v;
      # A file in this repo: its path (base/apps.nix). Anything else is NixOS
      # itself adding it for something a repo file turned on (programs.steam).
      file =
        f:
        let
          m = builtins.match ".*-source/(nixos/modules/.*)\\.nix" f;
        in
        if lib.hasPrefix "${toString src}/" f then
          lib.removePrefix "${toString src}/" f
        else if m != null then
          "NixOS (${lib.head m})"
        else
          f;
      where =
        name: system:
        let
          c = system.config;
          sys = lib.unique (
            map (d: file d.file) (
              lib.filter (
                d: lib.any matches (lib.toList (unwrap d.value))
              ) system.options.environment.systemPackages.definitionsWithLocations
            )
          );
          home = lib.attrNames (
            lib.filterAttrs (
              _: hm: lib.any matches hm.home.packages || (hm.programs.${pkg}.enable or false) == true
            ) c.home-manager.users
          );
          flat = lib.filter (id: lib.hasInfix (lib.toLower pkg) (lib.toLower id)) (flatpakIds c);
          parts =
            lib.optional (sys != [ ]) "everyone, from ${lib.concatStringsSep ", " sys}"
            ++ lib.optional (home != [ ]) "own setup of ${lib.concatStringsSep ", " home}"
            ++ lib.optional (flat != [ ]) "Flatpak ${lib.concatStringsSep ", " flat}";
        in
        "${name}: ${if parts == [ ] then "-" else lib.concatStringsSep "; " parts}";
    in
    lib.concatStringsSep "\n" (lib.mapAttrsToList where hosts) + "\n";
in
{
  show = lib.mapAttrs show hosts;
  list = lib.mapAttrs list hosts;
  inherit has;
}

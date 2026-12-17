# From the checkout root, run
# nix eval --offline --impure --json .#nixosConfigurations.fw13 --apply 'import ./experiments/preferences.nix'
system:

let
  inherit (system.pkgs) lib;
  evaluate = modules: (system.extendModules { inherit modules; }).config.my.terminal.font.size;
  adapted = { config, ... }: {
    my.terminal.font.size = lib.mkForce (
      if !config.my.policy.rehearsal && config.my.display.scale != null then 13 else 11
    );
  };
  results = {
    literal = evaluate [ { my.display.scale = lib.mkForce null; } ];
    adapted = evaluate [ adapted ];
    otherDevice = evaluate [ adapted { my.display.scale = lib.mkForce null; } ];
    otherPolicy = evaluate [ adapted { my.policy.rehearsal = true; } ];
    override = evaluate [ { my.terminal.font.size = lib.mkForce 12; } ];
  };
  rejected = module: !(builtins.tryEval (evaluate [ module ])).success;
in
assert results == {
  literal = system.config.my.terminal.font.size;
  adapted = 13;
  otherDevice = 11;
  otherPolicy = 11;
  override = 12;
};
assert rejected { my.terminal.font.size = lib.mkForce 0; };
assert rejected ({ config, ... }: {
  my.terminal.font.size = lib.mkForce (if config.my.policy.rehearsal then 11 else 0);
});
assert rejected ({ config, ... }: {
  my.terminal.font.size = lib.mkForce (if config.my.display.scale == null then 11 else "large");
});
results

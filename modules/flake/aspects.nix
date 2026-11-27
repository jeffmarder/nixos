# `config.aspects.<class>.<name>`: the thing you import.
#
# Files *define* aspects by writing to `flake.modules.<class>.<name>` (several
# files may add to the same aspect, e.g. everything under modules/core adds to
# `core`). Hosts and roles *import* them from here instead, because this view:
#
# 1. gives each aspect a unique `key`, so the module system imports it once even
#    when two roles both include it (otherwise: duplicate-declaration errors);
# 2. records the aspect's name in `my.aspects`, so every host can report exactly
#    which aspects it ended up with (`just show <host>`), no hand-kept lists.
{ lib, config, ... }:
let
  # Declared once per evaluation thanks to its fixed key.
  aspectsOption = {
    key = "aspect-inventory-option";
    options.my.aspects = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Names of the aspects imported into this configuration.";
    };
  };
in
{
  options.aspects = lib.mkOption {
    description = "Importable, de-duplicated view of flake.modules.";
    type = lib.types.raw;
    readOnly = true;
  };

  config.aspects = lib.mapAttrs (
    class:
    lib.mapAttrs (
      name: module: {
        key = "aspect/${class}/${name}";
        imports = [
          module
          aspectsOption
          { my.aspects = [ name ]; }
        ];
      }
    )
  ) config.flake.modules;
}

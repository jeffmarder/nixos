#!/usr/bin/env bash
# Run in a private scratch directory containing the harness and a local clone.
set -euo pipefail
case "$1" in
  normal) src=source; extra= ;;
  writable) src=source; extra=./writable.nix ;;
  replay) src=replay; extra= ;;
  private) src=source; extra='(import ./playground.nix normal.config)' ;;
  *) exit 2 ;;
esac
export LAB_SOURCE="$PWD/$src"
nix build --no-link --print-out-paths --no-write-lock-file --impure --expr "
  let normal = (builtins.getFlake (builtins.getEnv \"LAB_SOURCE\")).nixosConfigurations.vm.extendModules {
    modules = [ ./guest.nix ];
  };
  in (normal.extendModules { modules = [ $extra ]; }).config.system.build.toplevel
" > "$1.out"
cat "$1.out"

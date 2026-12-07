# Disposable guest only. The flake selects between real, prebuilt NixOS
# specialisations, so the test needs no external network or binary cache.
set -euo pipefail
git config --global user.email fixture@localhost
git config --global user.name fixture
mkdir -p /srv/updates
cd /srv/updates
git init -q -b main input
git init -q -b published release
cd input
realpath /run/current-system/specialisation/published > selected
echo '{ outputs = {self}: { selected = builtins.replaceStrings ["\n"] [""] (builtins.readFile ./selected); }; }' > flake.nix
git add .
git commit -qm 'Select the release system'
systemctl start fixture-git
cd ../release
cat > flake.nix <<'FLAKE'
{
  inputs.choice.url = "git://127.0.0.1/input";
  outputs = { self, choice }: let
    mode = builtins.readFile ./mode;
    selected = if mode == "experiment" then builtins.readFile ./experiment else choice.selected;
  in {
    inventory.sections.machine = [ { label = "Mode"; items = [ mode ]; } ];
    nixosConfigurations.machine.config.system.build.toplevel =
      if mode == "broken" then builtins.derivation {
        name = "deliberately-failing-update";
        system = "x86_64-linux";
        builder = let bash = builtins.readFile ./bash; in
          builtins.appendContext (bash + "/bin/bash") { ${bash}.path = true; };
        args = [ "-c" "echo deliberate-build-failure >&2; exit 42" ];
      } else builtins.appendContext selected { ${selected}.path = true; };
  };
}
FLAKE
printf release > mode
printf %s "$(realpath /run/current-system/specialisation/experiment)" > experiment
bash=$(realpath /run/current-system/sw/bin/bash)
printf %s "${bash%/bin/bash}" > bash
git add .
nix flake lock
git add flake.lock
git commit -qm 'Reviewed release and lock'
cd ../input
realpath /run/current-system/specialisation/experiment > selected
git commit -qam 'Upstream input moved after publication'
git clone -q /srv/updates/release /root/nixos
cp /etc/fixture/justfile /root/nixos
mkdir -p /root/nixos/base/updates /root/nixos/lib
cp /etc/fixture/inventory.py /root/nixos/lib
cp /etc/fixture/preview.sh /root/nixos/base/updates
printf experiment > /root/nixos/mode

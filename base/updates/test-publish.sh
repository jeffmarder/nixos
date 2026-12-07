# Run from the repository root in nix develop. All refs live in the fixture.
set -euo pipefail
helper=$PWD/base/updates/publish.sh
editor=$PWD/lib/edit-packages.sh
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export GIT_AUTHOR_NAME=Fixture GIT_COMMITTER_NAME=Fixture
export GIT_AUTHOR_EMAIL=fixture@example.invalid GIT_COMMITTER_EMAIL=fixture@example.invalid
git init -q -b main "$root/input"
echo one > "$root/input/version"
git -C "$root/input" add version
git -C "$root/input" commit -qm one
git init -q --bare "$root/remote"
git init -q -b main "$root/local"
cd "$root/local"
git remote add origin "$root/remote"
# A real Nix derivation suffices for the required evaluation.
cat > flake.nix <<'FLAKE'
{
  inputs.fixture = { url = "git+file://INPUT"; flake = false; };
  outputs = {self, fixture}: {
    nixosConfigurations.vm.config.system.build.toplevel =
      assert builtins.readFile ./choice != "invalid\n";
      builtins.derivation { name = "system"; system = "x86_64-linux"; builder = "/unused"; };
  };
}
FLAKE
python3 -c 'from pathlib import Path; import sys; p = Path("flake.nix"); p.write_text(p.read_text().replace("INPUT", sys.argv[1]))' "$root/input"
git add flake.nix
nix flake lock
mkdir -p lib roles hosts/vm
cp "$editor" lib/edit-packages.sh
echo retired-app > roles/dev.packages
touch hosts/vm/default.nix
echo start > choice
git add .
git commit -qm initial
published() { git --git-dir="$root/remote" rev-parse refs/heads/published; }
approve() { bash "$helper" "$@" <<< y; }
approve publish
[[ "$(published)" == "$(git rev-parse HEAD)" ]]
before=$(published)
echo two > "$root/input/version"
git -C "$root/input" commit -qam two
bash "$helper" refresh "$root/remote"
[[ "$(published)" != "$before" ]]
[[ "$(git --git-dir="$root/remote" diff --name-only "$before" published)" == flake.lock ]]
[[ -z "$(git status --porcelain)" ]]
git clone -q -b published "$root/remote" "$root/shared"
echo shared > "$root/shared/choice"
git -C "$root/shared" commit -qam shared
git -C "$root/shared" push -q origin HEAD:published
shared=$(published)
echo local > choice
git commit -qam local
if approve publish; then exit 1; fi
bash "$helper" resolve choice later
[[ -z "$(git status --porcelain)" && "$(published)" == "$shared" ]]
review=$(git rev-parse --absolute-git-dir)/nixos-publication/review
[[ "$(git -C "$review" show :2:choice)" == local && "$(git -C "$review" show :3:choice)" == shared ]]
bash "$helper" defer
[[ ! -d "$review" ]]
id=$(bash "$helper" resume)
bash "$helper" resume "$id"
[[ "$(git -C "$review" show :2:choice)" == local && "$(git -C "$review" show :3:choice)" == shared ]]
bash "$helper" resolve choice local
approve continue
[[ "$(git --git-dir="$root/remote" show published:choice)" == local ]]
git merge-base --is-ancestor "$shared" "$(published)"
# Both sides add at the same place; put the local addition on just one host.
git -C "$root/shared" pull -q --ff-only
echo shared-app > "$root/shared/roles/dev.packages"
git -C "$root/shared" commit -qam shared-package
git -C "$root/shared" push -q origin HEAD:published
echo local-app >> roles/dev.packages
git commit -qam local-package
if approve publish; then exit 1; fi
bash "$helper" resolve roles/dev.packages host/vm
approve continue
[[ "$(git --git-dir="$root/remote" show published:roles/dev.packages)" == shared-app ]]
[[ "$(git --git-dir="$root/remote" show published:hosts/vm/packages)" == local-app ]]
good=$(published)
echo invalid > choice
git commit -qam invalid
if approve publish; then exit 1; fi
[[ "$(published)" == "$good" && -z "$(git status --porcelain)" ]]
bash "$helper" defer
[[ ! -d "$review" ]]
echo "PASS: published, deferred conflict, resolved, and rejected invalid merged intent."

# Tests publish.sh against throwaway Git repositories (no network, no VM).
# From the repository root, with nix and git: bash base/updates/test-publish.sh
set -euo pipefail
helper=$PWD/base/updates/publish.sh
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export GIT_AUTHOR_NAME=Fixture GIT_COMMITTER_NAME=Fixture
export GIT_AUTHOR_EMAIL=fixture@example.invalid GIT_COMMITTER_EMAIL=fixture@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null
fail() { echo "FAIL: $*" >&2; exit 1; }

# An input that `refresh` can move forward.
git init -q -b main "$root/input"
echo one > "$root/input/version"
git -C "$root/input" add version
git -C "$root/input" commit -qm one

# A minimal flake with one "host", which fails to evaluate if choice says so.
git init -q --bare "$root/remote"
git init -q -b main "$root/local"
cd "$root/local"
git remote add origin "$root/remote"
cat > flake.nix <<FLAKE
{
  inputs.fixture = { url = "git+file://$root/input"; flake = false; };
  outputs = { self, fixture }: {
    nixosConfigurations.vm.config.system.build.toplevel =
      assert builtins.readFile ./choice != "invalid\n";
      builtins.derivation { name = "system"; system = "x86_64-linux"; builder = "/unused"; };
  };
}
FLAKE
echo start > choice
git add flake.nix choice
nix flake lock
git add flake.lock
git commit -qm initial

published() { git --git-dir="$root/remote" rev-parse "refs/heads/published${1:-}"; }
publish() { bash "$helper" publish <<< y; }

# 1. The first publication creates the branch.
publish
[[ "$(published)" == "$(git rev-parse HEAD)" ]] || fail "first publication"

# 2. refresh moves the input forward on the published branch only.
before=$(published)
echo two > "$root/input/version"
git -C "$root/input" commit -qam two
bash "$helper" refresh "$root/remote"
[[ "$(published '~1')" == "$before" ]] || fail "refresh should add one commit"
[[ "$(git --git-dir="$root/remote" diff --name-only "$before" published)" == flake.lock ]] || fail "refresh changed more than flake.lock"

# 3. A local commit is published together with that update (a merge).
echo local > choice
git commit -qam local
publish
git merge-base --is-ancestor "$before" HEAD || fail "merge"
[[ "$(published)" == "$(git rev-parse HEAD)" ]] || fail "publish after refresh"
[[ "$(git --git-dir="$root/remote" show published:choice)" == local ]] || fail "local change not published"

# 4. Both sides changed the same line: publish stops in a normal Git merge.
git clone -q -b published "$root/remote" "$root/other"
echo other > "$root/other/choice"
git -C "$root/other" commit -qam other
git -C "$root/other" push -q origin HEAD:published
other=$(published)
echo mine > choice
git commit -qam mine
if publish; then fail "a conflict should stop publish"; fi
[[ "$(published)" == "$other" ]] || fail "a conflict must not publish"
git rev-parse -q --verify MERGE_HEAD >/dev/null || fail "expected a merge in progress"
echo mine > choice
git commit -qam "Merge published"
publish
[[ "$(git --git-dir="$root/remote" show published:choice)" == mine ]] || fail "resolved merge not published"
git merge-base --is-ancestor "$other" "$(published)" || fail "lost the other machine's commit"

# 5. A commit that doesn't evaluate is never published.
good=$(published)
echo invalid > choice
git commit -qam invalid
if publish; then fail "an invalid commit was published"; fi
[[ "$(published)" == "$good" ]] || fail "branch moved after a failed check"

# 6. Saying no publishes nothing.
echo fine > choice
git commit -qam fine
if bash "$helper" publish <<< n; then fail "declined publication succeeded"; fi
[[ "$(published)" == "$good" ]] || fail "branch moved after declining"

echo "PASS: first publish, input refresh, merge, conflict, invalid commit, declined."

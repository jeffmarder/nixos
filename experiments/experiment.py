"""Only two KConfig values and explicit requests cross the trial boundary."""
import argparse
import copy
import fcntl
import hashlib
import secrets
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

ROOT = Path("/home/.playground")
STATE = Path.home() / ".local/state/nixos-playground"
SCOPES = {
    "animation": "kdeglobals [KDE] AnimationDurationFactor -> modules/plasma.nix, all Plasma devices",
    "scrolling": "kcminputrc NaturalScroll -> environment.nix my.when.laptop.touchpad.naturalScroll, ALL laptops (Plasma and GNOME)",
    "ed": "explicit ed request -> modules/core.nix, all devices",
}


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def output(*args, cwd=None):
    return subprocess.check_output(args, cwd=cwd, text=True).strip()


def load(path):
    require(path.exists(), f"{path.name} missing. Wait for baseline capture or check trial setup.")
    require(path.resolve(strict=True) == path and path.is_file()
            and path.stat().st_size <= 16384, "Unexpected observation path")
    return json.loads(path.read_text())


def save(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as f:
        json.dump(data, f)
    os.replace(f.name, path)


def typed(key, raw):
    if key == "scrolling":
        require(raw in ("true", "false"), "Missing or invalid NaturalScroll")
        return raw == "true"
    require(re.fullmatch(r"[0-9]{1,2}(\.[0-9]{1,8})?", raw), "Missing or invalid animation factor")
    return float(raw)


def read(home, spec):
    folder = home / ".config"
    require(folder.resolve(strict=True) == folder, "Unexpected config directory")

    def key(file, groups, name):
        path = folder / file
        require(path.resolve(strict=True) == path and path.is_file()
                and path.stat().st_nlink == 1, "Unexpected KConfig file")
        args = [arg for group in groups for arg in ("--group", group)]
        return output("kreadconfig6", "--file", path, *args, "--key", name)

    result = {"animation": typed("animation", key("kdeglobals", ["KDE"], "AnimationDurationFactor"))}
    if spec["id"]:
        result["scrolling"] = typed("scrolling", key("kcminputrc", ["Libinput", *spec["id"].split("/")], "NaturalScroll"))
    return result


def review(declared, start, final, requests):
    require(start.keys() == final.keys() == declared.keys(), "Incomplete baseline")
    changes = {}
    for name, value in final.items():
        for v in (value, start[name]):
            require((name == "scrolling" and type(v) is bool) or
                    (name == "animation" and type(v) is float and math.isfinite(v) and 0 <= v < 100),
                    "Invalid observation")
        if start[name] != declared[name]:
            print(name, "pre-existing drift", declared[name], "->", start[name])
        if value != start[name]:
            changes[name] = value
            print(SCOPES[name], start[name], "->", value)
    require(isinstance(requests, list) and all(x in ("ed", "gimp") for x in requests), "Unknown package")
    if "ed" in requests:
        changes["ed"] = True
        print(SCOPES["ed"])
    if "gimp" in requests:
        print("GIMP requested, already installed by modules/media.nix. No edit.")
    print("Observed", ", ".join(final), "and explicit package requests. Other files and settings are outside coverage.")
    print("New desktops and kernels require a system build.")
    if not changes:
        print("No changes.")
    return changes


def trial(args):
    home = Path.home()
    spec = load(Path(os.environ["PLAYGROUND_SPEC"]))
    require(output("findmnt", "-n", "-M", "/home", "-o", "FSROOT") == "/@home/.playground"
            and home == Path(spec["home"]) and home.resolve() == home, "Not a private session")
    baseline = home / ".playground-baseline"
    requests = home / ".playground-requests"
    if args.action == "baseline":
        if not baseline.exists():
            previous = read(home, spec)
            for _ in range(15):
                time.sleep(2)
                current = read(home, spec)
                if current == previous:
                    save(baseline, {"start": current, "declared": spec["declared"],
                                    "generation": str(Path("/run/current-system").resolve())})
                    return
                previous = current
            raise SystemExit("Session did not settle")
        return
    record = load(baseline)
    validate(record, spec["declared"], str(Path("/run/current-system").resolve()))
    packages = load(requests) if requests.exists() else []
    if args.action == "add":
        if args.package == "ed":
            link = home / ".local/bin/ed"
            link.parent.mkdir(parents=True, exist_ok=True)
            require(link.parent.resolve() == link.parent, "Unexpected package directory")
            if not link.is_symlink() or link.readlink() != Path(spec["ed"]):
                link.symlink_to(spec["ed"])
            print(output(link, "--version").splitlines()[0])
        packages = sorted(set(packages + [args.package]))
        save(requests, packages)
    review(record["declared"], record["start"], read(home, spec), packages)


def evaluate(repo):
    expression = Path(os.environ.get("PLAYGROUND_OBSERVE", Path(__file__).with_name("observe.nix")))
    return json.loads(output("nix", "eval", "--no-write-lock-file", "--json", ".#nixosConfigurations",
                             "--apply", expression.read_text(), cwd=repo))


def source(repo):
    require(not output("git", "status", "--porcelain", "--untracked-files=no", cwd=repo),
            "Tracked changes conflict with the recorded source. Review them first.")
    return {"revision": output("git", "rev-parse", "HEAD", cwd=repo),
            "lock": hashlib.sha256((repo / "flake.lock").read_bytes()).hexdigest()}


def edit(repo, selected, declared):
    for key, value in selected.items():
        if key == "animation":
            path, prefix = "modules/plasma.nix", "          kdeglobals.KDE.AnimationDurationFactor = "
        elif key == "scrolling":
            path, prefix = "environment.nix", "        naturalScroll = "
        elif key == "ed":
            path = "modules/core.nix"
            old = "        bat eza fastfetch fd fzf htop jq neovim ripgrep tree zip unzip\n"
            new = old.replace("bat eza", "bat ed eza")
        else:
            raise SystemExit("Unknown change")
        if key != "ed":
            old = prefix + json.dumps(declared[key]) + ";\n"
            new = prefix + json.dumps(value, allow_nan=False) + ";\n"
        file = repo / path
        require(file.resolve() == file, "Unexpected source path")
        lines = file.read_text().splitlines(keepends=True)
        require(lines.count(old) == 1, "Expected one literal assignment. Review this expression manually.")
        lines[lines.index(old)] = new
        file.write_text("".join(lines))


def promote(repo, record, selected, exports):
    expected = copy.deepcopy(record["outputs"])
    for key, value in selected.items():
        if key == "scrolling":
            expected["laptop"].update(scrolling=value, gnome=value)
        else:
            for desktop in expected.values():
                desktop[key] = value
    exports.mkdir(parents=True, exist_ok=True)
    dest = Path(tempfile.mkdtemp(dir=exports))
    tree = dest / "review"
    subprocess.run(["git", "worktree", "add", "--detach", tree, record["source"]["revision"]],
                   cwd=repo, check=True)
    print("Review worktree", tree)
    edit(tree, selected, record["declared"])
    results = evaluate(tree)
    print(json.dumps(results, indent=2))
    require(results == expected, "Native outputs differ from the approved scope")
    patch = subprocess.check_output(["git", "diff", "--no-ext-diff"], cwd=tree)
    require(patch, "Empty patch")
    (dest / "approved.patch").write_bytes(patch)
    print(patch.decode(), dest / "approved.patch")


def normal_mount():
    require(output("findmnt", "-n", "-M", "/home", "-o", "FSROOT,FSTYPE").split() == ["/@home", "btrfs"]
            and Path("/home").resolve() == Path("/home")
            and Path("/home").stat().st_uid == 0 and not Path("/home").stat().st_mode & 0o022,
            "Requires normal boot with a root-owned @home mount")


def validate(record, declared, generation):
    require(record["generation"] == generation and record["declared"] == declared,
            "Stale baseline or generation")


def unmounted(path, lines):
    for line in lines:
        _, _, _, root, mount, *_ = line.split()
        for item, target in ((root, "/@home/" + path.name), (mount, str(path))):
            require(item != target and not item.startswith(target + "/"), "Trial is mounted")


def identity(path):
    require(path.parent == ROOT.parent and not path.is_symlink() and path.is_dir()
            and path.stat().st_uid == 0 and path.stat().st_ino == 256, "Unexpected subvolume")
    unmounted(path, Path("/proc/self/mountinfo").read_text().splitlines())
    info = output("sudo", "btrfs", "subvolume", "show", path)
    uuid = re.search(r"^\s*UUID:\s+([0-9a-f-]{36})$", info, re.M)
    require(uuid, "Could not identify private subvolume")
    return uuid[1]


def resource(record, manifest, discard):
    normal_mount()
    token = record["token"]
    require(re.fullmatch("[a-f0-9]{32}", token), "Invalid resource token")
    stage = ROOT.with_name(".playground-" + token)
    for path in (ROOT, stage):
        require(not path.is_symlink(), "Refusing substituted path")
    require(not (ROOT.exists() and stage.exists()), "Conflicting resources")
    if discard and not (ROOT.exists() or stage.exists()):
        require(record["phase"] in ("creating", "deleting"), "Missing resource")
        manifest.unlink()
        return
    if not ROOT.exists() and not stage.exists():
        require(record["phase"] == "creating", "Missing resource")
        subprocess.run(["sudo", "btrfs", "subvolume", "create", stage], check=True)
    path = ROOT if ROOT.exists() else stage
    uuid = identity(path)
    if "uuid" not in record:
        require(path == stage and record["phase"] == "creating", "Unrecognized resource")
        record["uuid"] = uuid
        save(manifest, record)
    require(record["uuid"] == uuid, "Private subvolume was replaced")
    if discard:
        record["phase"] = "deleting"
        save(manifest, record)
        subprocess.run(["sudo", "btrfs", "subvolume", "delete", path], check=True)
        manifest.unlink()
    else:
        require(record["phase"] != "deleting", "Retry discard")
        if path == stage:
            subprocess.run(["sudo", "chmod", "755", stage], check=True)
            subprocess.run(["sudo", "mv", "-Tn", stage, ROOT], check=True)
            require(not stage.exists() and identity(ROOT) == uuid, "Activation conflict")
        record["phase"] = "ready"
        save(manifest, record)


def normal(args):
    normal_mount()
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    require(STATE.resolve() == STATE, "Unexpected state directory")
    lock = os.open(STATE, os.O_DIRECTORY)
    fcntl.flock(lock, fcntl.LOCK_EX)
    manifest = STATE / "active.json"
    repo = Path.cwd().resolve()
    if args.action == "create" and not manifest.exists():
        require(not ROOT.exists() and not ROOT.is_symlink(), "Existing private path")
        base = source(repo)
        outputs = evaluate(repo)
        generation = Path("/run/current-system").resolve()
        expected = output("nix", "eval", "--raw", "--no-write-lock-file",
                          ".#nixosConfigurations.fw13-experiments.config.system.build.toplevel.outPath")
        require(str(generation) == expected, "Build and boot the matching experiments generation first")
        spec = json.loads(output("nix", "eval", "--json", "--no-write-lock-file", ".#nixosConfigurations.fw13",
                                  "--apply", "s: s.config.my.device.touchpadId"))
        save(manifest, {"source": base, "outputs": outputs, "device": "fw13", "desktop": "plasma",
                        "generation": expected, "id": spec, "token": secrets.token_hex(16), "phase": "creating",
                        "declared": {k: outputs["laptop"][k] for k in ("animation", "scrolling")}})
    record = load(manifest)
    if args.action == "discard":
        if input("Delete the private Playground home and all files inside it? [y/N] ").lower() != "y":
            return
        resource(record, manifest, True)
        return
    if args.action == "create":
        require(record["source"] == source(repo) and record["generation"] == str(Path("/run/current-system").resolve()),
                "Stale creation. Review the original inputs.")
        resource(record, manifest, False)
        print("Boot the playground specialisation. Wait for playground-baseline before editing.")
        return
    require(record["phase"] == "ready" and identity(ROOT) == record["uuid"], "Inactive trial")
    home = ROOT / Path.home().name
    baseline = load(home / ".playground-baseline")
    expected = Path(record["generation"]) / "specialisation/playground"
    require(expected.exists(), "Missing recorded system generation")
    validate(baseline, record["declared"], str(expected.resolve()))
    requests = home / ".playground-requests"
    changes = review(record["declared"], baseline["start"], read(home, record),
                     load(requests) if requests.exists() else [])
    if args.action != "promote":
        return
    dirty = output("git", "status", "--porcelain", "--untracked-files=no", cwd=repo)
    if dirty or source(repo) != record["source"]:
        print("Source or lockfile changed. Re-evaluating current outputs.")
        print(evaluate(repo))
        raise SystemExit("Reconcile with the recorded source before promotion.")
    selected = {k: v for k, v in changes.items()
                if input("Approve " + SCOPES[k] + "? [y/N] ").lower() == "y"}
    if selected:
        require(source(repo) == record["source"], "Source changed during review")
        promote(repo, record, selected, STATE / "exports")


def main():
    parser = argparse.ArgumentParser(description="Playground captures Plasma edits. New desktops and kernels need a build.")
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("create").add_argument("name", choices=["playground"])
    commands.add_parser("add").add_argument("package", choices=["gimp", "ed"])
    for action in ("baseline", "diff", "promote", "discard"):
        commands.add_parser(action)
    args = parser.parse_args()
    if os.environ.get("PLAYGROUND_SPEC"):
        require(args.action in ("baseline", "add", "diff"), "Return to normal boot for this operation")
        trial(args)
    else:
        require(args.action not in ("add", "baseline"), "Boot Playground for this operation")
        normal(args)


if __name__ == "__main__":
    main()

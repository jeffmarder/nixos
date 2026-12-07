"""Adopt a supported bare uv request or stable Flathub app after inspection."""
import fcntl
import json
import os
import re
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

kind, name, scope = sys.argv[1:]
if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._-]*", name):
    sys.exit("Invalid resource name.")
if kind == "uv":
    directory = subprocess.check_output(["uv", "tool", "dir"], text=True).strip()
    receipt = Path(directory) / name / "uv-receipt.toml"
    if not receipt.is_file():
        sys.exit(f"No installed uv receipt for {name}.")
    tool = tomllib.loads(receipt.read_text())["tool"]
    # Preserve the distinction between a bare request and constraints, extras,
    # local paths, Python runtime selections, URLs and installer overrides.
    if tool.get("requirements") != [{"name": name}] or set(tool) - {"requirements", "entrypoints"}:
        sys.exit("This receipt has additional requirements. Keep it in the project dev shell.")
    subprocess.run(["bash", "lib/edit-packages.sh", "add", name, scope], check=True)
elif kind in ("flatpak", "remove-flatpak"):
    if scope not in ("role/gaming", "role/productivity"):
        sys.exit("Choose role/gaming or role/productivity for declarative system Flatpaks.")
    if kind == "flatpak":
        rows = subprocess.check_output(
            ["flatpak", "list", "--app", "--columns=application,branch,origin"], text=True)
        if [name, "stable", "flathub"] not in [row.split("\t") for row in rows.splitlines()]:
            sys.exit("Adoption requires an installed stable app from flathub.")
    decl = Path("roles") / (scope.split("/")[1] + ".flatpaks.json")
    lock = subprocess.check_output(["git", "rev-parse", "--git-path", "package-list.lock"], text=True).strip()
    with open(lock, "a") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        apps = json.loads(decl.read_text())
        if kind == "flatpak":
            if name in apps:
                sys.exit(0)
            apps.append(name)
        else:
            if name not in apps:
                sys.exit(f"{name} is not declared in {scope}.")
            apps.remove(name)
        with tempfile.NamedTemporaryFile(mode="w", dir=decl.parent, delete=False) as out:
            out.write(json.dumps(apps, indent=2) + "\n")
        os.replace(out.name, decl)
else:
    sys.exit("Expected uv or flatpak.")

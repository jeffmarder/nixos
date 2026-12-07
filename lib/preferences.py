"""Explicit delivery of the tracked Zed settings to a writable checkout."""
import fcntl
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

relative = Path("config/zed/settings.json")
target = Path.cwd() / relative
live = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "zed/settings.json"
incoming = Path("/etc/nixos-preferences/zed/settings.json")
state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "nixos-preferences/zed"


def save(path, content):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        file.write(content)
        if path.exists():
            os.fchmod(file.fileno(), path.stat().st_mode & 0o777)
    os.replace(file.name, path)


def adopt():
    """Offer only edits to existing scalar preferences. Never stage an app directory."""
    if live.resolve() != target or target.is_symlink() or not target.is_file():
        sys.exit("Open the checkout linked to the live Zed settings first.")
    diff = subprocess.check_output(
        ["git", "diff", "--no-ext-diff", "--no-textconv", "--no-color", "--unified=0", "--", str(relative)],
        text=True,
    )
    hunks = re.split(r"(?=^@@ )", diff, flags=re.MULTILINE)[1:]
    scalar = re.compile(r'\s*"(ui_font_size|buffer_font_size|cursor_blink|vim_mode)"\s*:\s*(true|false|[0-9]+(?:\.[0-9]+)?)\s*,?\s*')
    selected = []
    for hunk in hunks:
        keys = {"+": [], "-": []}
        for line in hunk.splitlines()[1:]:
            match = scalar.fullmatch(line[1:])
            if line[:1] not in keys or not match:
                break
            key, value = match.groups()
            if (key in ("vim_mode", "cursor_blink")) != (value in ("true", "false")):
                break
            keys[line[0]].append(key)
        else:
            if keys["+"] and keys["+"] == keys["-"]:
                # The hunk heading can contain unrelated source context.
                header, body = hunk.split("\n", 1)
                selected.append(header.split(" @@", 1)[0] + " @@\n" + body)
    if not selected:
        sys.exit("No eligible Zed font-size, cursor-blink or Vim-mode edits. Other changes stay local.")
    patch = f"--- a/{relative}\n+++ b/{relative}\n"
    for hunk in selected:
        print(hunk, end="")
        if input("Stage this preference change? [y/N] ").lower() == "y":
            patch += hunk
    if "\n@@ " in patch:
        subprocess.run(["git", "apply", "--cached", "--unidiff-zero", "-"], input=patch, text=True, check=True)


def reconcile(source, choice):
    if live.resolve() != target or target.is_symlink() or not target.is_file():
        sys.exit("Open the checkout linked to the live Zed settings first.")
    subprocess.run(["git", "ls-files", "--error-unmatch", str(relative)], check=True,
                   stdout=subprocess.DEVNULL)
    new = source.read_bytes()
    local = target.read_bytes()
    previous = state / "last-delivered"
    old = previous.read_bytes() if previous.is_file() else None
    if local != new and (new != old or choice == "shared"):
        if local != old and choice == "later":
            sys.exit("Local and delivered Zed settings differ. Both are intact. Compare with just drift. "
                     "Use just sync-zed shared or just sync-zed local.")
        if choice != "local":
            # Preserve even edits that arrive after the comparison. Close the
            # application before choosing shared, as for a manual file merge.
            with tempfile.NamedTemporaryFile(dir=state, prefix="before-", delete=False) as backup:
                backup.write(target.read_bytes())
            if Path(backup.name).read_bytes() != local:
                sys.exit("Zed changed the file during review. Retry after closing Zed.")
            save(target, new)
            print(f"Delivered Zed settings. Previous contents: {backup.name}")
    save(previous, new)
    if target.read_bytes() != new:
        print("Kept local Zed settings. Use just adopt zed to review hunks for publication.")


if __name__ == "__main__":
    choice = sys.argv[1]
    if choice == "adopt":
        adopt()
        sys.exit(0)
    if choice not in ("local", "shared", "later"):
        sys.exit("Choose shared, local or later.")
    state.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (state / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        reconcile(incoming, choice)

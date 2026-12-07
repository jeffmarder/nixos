"""Render the declared Nix inventory and identify observable local systems."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def host_name(value):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9-]*", value):
        raise argparse.ArgumentTypeError(f"Invalid host name: {value}")
    return value


def runtime(host):
    if host != os.uname().nodename or not Path("/etc/NIXOS").is_file():
        return None

    def target(path):
        try:
            return str(Path(path).resolve(strict=True))
        except FileNotFoundError:
            return None

    return {
        "running": target("/run/current-system"),
        "nextBoot": target("/nix/var/nix/profiles/system"),
    }


def inventory(host):
    data = subprocess.check_output(["nix", "eval", "--json", f".#inventory.sections.{host}"])
    return {section["label"]: section["items"] for section in json.loads(data)}


def difference(left, right):
    result = {}
    for label, items in left.items():
        unique = sorted(set(items).difference(right.get(label, [])))
        if unique:
            result[label] = unique
    return result


def main():
    cli = argparse.ArgumentParser()
    commands = cli.add_subparsers(dest="command", required=True)
    show = commands.add_parser("show")
    compare = commands.add_parser("compare")
    compare.add_argument("left", type=host_name)
    for parser in (show, compare):
        parser.add_argument("host", nargs="?", type=host_name, default=os.uname().nodename)
        parser.add_argument("--json", action="store_true")
    # just supplies an empty trailing argument when the format is omitted.
    args = cli.parse_args([arg for arg in sys.argv[1:] if arg])
    if args.command == "show":
        if args.json:
            state = {"host": args.host, "declared": inventory(args.host), "runtime": runtime(args.host)}
            print(json.dumps(state, indent=2))
        else:
            subprocess.run(["nix", "eval", "--raw", f".#inventory.show.{args.host}"], check=True)
        return

    left = inventory(args.left)
    right = left if args.left == args.host else inventory(args.host)
    sides = [(args.left, difference(left, right)), (args.host, difference(right, left))]
    if args.json:
        result = [
            {"host": host, "onlyDeclared": diff, "runtime": runtime(host)}
            for host, diff in sides
        ]
        print(json.dumps(result, indent=2))
    else:
        for index, (host, diff) in enumerate(sides):
            if index:
                print()
            print(f"Only on {host}:")
            for line in sorted(f"  {label}: {item}" for label, items in diff.items() for item in items):
                print(line)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)

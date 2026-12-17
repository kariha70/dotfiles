"""Print a deterministic snapshot of symlinks and regular files under a directory."""

from __future__ import annotations

import argparse
import hashlib
import os
import sys


def snapshot(root: str, hash_files: bool) -> list[str]:
    entries: list[str] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames.sort()
        for name in sorted(dirnames + filenames):
            full = os.path.join(dirpath, name)
            rel = "./" + os.path.relpath(full, root)
            if os.path.islink(full):
                entries.append(f"{rel} -> {os.readlink(full)}\n")
            elif os.path.isfile(full):
                with open(full, "rb") as handle:
                    raw = handle.read()
                if hash_files:
                    digest = hashlib.sha256(raw).hexdigest()
                    entries.append(f"{digest}  {rel}\n")
                else:
                    # repr(bytes) is lossless for arbitrary bytes and trailing
                    # newlines, and ends with a closing quote before `\n`.
                    entries.append(f"{rel} {raw!r}\n")
    return sorted(entries)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--hash", action="store_true", help="Hash file contents with SHA256 instead of printing them.")
    parser.add_argument("root", help="Directory to snapshot.")
    args = parser.parse_args()
    for line in snapshot(args.root, args.hash):
        sys.stdout.write(line)


if __name__ == "__main__":
    main()

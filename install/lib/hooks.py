"""Edit only the marked portions of Omarchy's own configuration files."""

import argparse
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile

HOME = Path.home()
BASH = HOME / ".bashrc"
GIT = HOME / ".config/git/config"
LEGACY = "# Added by the dotfiles repo (install/omarchy-config.sh)."
SHELL_BLOCK = [
    "# >>> dotfiles personal layer >>>",
    "# Added by the dotfiles repo (install/omarchy-config.sh); edit personal.sh there.",
    "[[ -f ~/.config/shell/personal.sh ]] && source ~/.config/shell/personal.sh",
    "# <<< dotfiles personal layer <<<",
]
GIT_BLOCK = [
    "# >>> dotfiles git layer >>>",
    "[include]",
    "\tpath = dotfiles.gitconfig",
    "# <<< dotfiles git layer <<<",
]


def replace_file(path, data):
    """Keep permissions and publish a complete file in a single rename."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        try:
            if path.exists():
                os.fchmod(tmp.fileno(), stat.S_IMODE(path.stat().st_mode))
            tmp.write(data)
            tmp.close()
            os.replace(tmp.name, path)
        finally:
            Path(tmp.name).unlink(missing_ok=True)


def edit_block(text, block, remove):
    # Match only known generated lines, even when a refresh or hand edit
    # removed a marker. Never delete an arbitrary range between markers.
    lines = text.splitlines(keepends=True)
    result = []
    i = 0
    inserted = False
    while i < len(lines):
        line = lines[i].rstrip("\r\n")
        legacy = block == GIT_BLOCK and line == LEGACY
        if line != block[0] and not legacy and not (block == SHELL_BLOCK and line == block[1]):
            if line == block[-1]:
                i += 1
                continue
            result.append(lines[i])
            i += 1
            continue
        # A complete legacy include already works. Keep it byte-for-byte
        # until it needs repair or the profile is removed.
        if legacy and not remove and not inserted and [
            part.rstrip("\r\n") for part in lines[i + 1:i + 3]
        ] == GIT_BLOCK[1:3]:
            result.extend(lines[i:i + 3])
            i += 3
            inserted = True
            continue
        i += 1
        # Git may append user-owned paths to the same [include] section.
        # Keep the header if any such entries follow our generated lines.
        header = None
        for expected in block[1:]:
            if i < len(lines) and lines[i].rstrip("\r\n") == expected:
                if expected == "[include]":
                    header = lines[i]
                i += 1
        if header and (remove or inserted):
            for following in lines[i:]:
                entry = following.lstrip()
                if not entry or entry.startswith(("#", ";")):
                    continue
                if not entry.startswith("["):
                    result.append(header)
                break
        if remove or inserted:
            if result and result[-1] == "\n":
                result.pop()
        else:
            result.extend(part + "\n" for part in block)
            inserted = True
    return "".join(result), inserted


def hook_changes(remove=False, skip_bash=False):
    for path, block in ((BASH, SHELL_BLOCK), (GIT, GIT_BLOCK)):
        if skip_bash and path == BASH:
            continue
        if path.is_symlink() or (path == GIT and (path.parent.is_symlink() or path.parent.parent.is_symlink())):
            print(f"Warning: leaving symlinked {path} untouched.", file=sys.stderr)
            continue
        if path.exists() and not path.is_file():
            raise ValueError(f"{path} must be a regular file")
        old = path.read_bytes() if path.exists() else None
        if old is None and remove:
            continue
        data = old or b""
        if path == BASH and old is None and Path("/etc/skel/.bashrc").is_file():
            data = Path("/etc/skel/.bashrc").read_bytes()
        if path == GIT and old is not None:
            subprocess.run(["git", "config", "--file", str(path), "--no-includes", "--list"],
                           stdout=subprocess.DEVNULL, check=True)
        text, found = edit_block(data.decode(errors="surrogateescape"), block, remove)
        if path == GIT:
            # Git parses quoted and differently spaced includes for us.
            check = subprocess.run(["git", "config", "--file", "-", "--no-includes",
                                    "--get-all", "include.path"], input=text.encode(errors="surrogateescape"),
                                   stdout=subprocess.PIPE)
            if check.returncode not in (0, 1):
                raise ValueError(f"Invalid Git configuration in {path}")
            includes = [v for v in check.stdout.splitlines() if v in
                        (b"dotfiles.gitconfig", b"./dotfiles.gitconfig", os.fsencode(path.with_name("dotfiles.gitconfig")))]
            if len(includes) > 1 and not remove:
                raise ValueError(f"Duplicate includes in {path}. Keep one dotfiles.gitconfig include.")
            found = bool(includes)
        if path == BASH and SHELL_BLOCK[2] in text.splitlines():
            found = True
        if not remove and not found:
            text += "\n" + "\n".join(block) + "\n"
        new = text.encode(errors="surrogateescape")
        if path == GIT and old != new:
            subprocess.run(["git", "config", "--file", "-", "--no-includes", "--list"],
                           input=new, stdout=subprocess.DEVNULL, check=True)
        if old != new:
            yield path, old, new


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["install", "preview", "check"])
    mode = parser.parse_args().mode
    changes = list(hook_changes())
    for path, _, data in changes:
        print(f"Update managed include in {path}")
        if mode == "install":
            replace_file(path, data)
    if mode == "check" and changes:
        sys.exit("Missing or incomplete Omarchy hooks. Run just restow.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"Omarchy configuration failed: {error}")

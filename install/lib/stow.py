"""Plan reversible changes around GNU Stow. Only touch declared package paths."""

import argparse
from contextlib import ExitStack
from datetime import datetime
import json
import os
from pathlib import Path
import subprocess
import sys

from hooks import HOME, hook_changes, replace_file

ROOT = Path(__file__).resolve().parents[2]
STATE = HOME / ".local/state/dotfiles/backups.json"


def owner(path, packages, stale=False):
    """Compare the first hop, since the Omarchy package itself contains links."""
    if not path.is_symlink():
        return None
    target = Path(os.path.abspath(path.parent / os.readlink(path)))
    relative = path.relative_to(HOME)
    for package in packages:
        source = ROOT / package / relative
        if not source.exists():
            continue
        if target == source or (target.name == source.name and target.parent.exists()
                                and source.parent.samefile(target.parent)):
            return package
        if stale and not target.exists() and str(target).endswith(f"/{package}/{relative}"):
            return package
    return None


def omarchy_agent_link(path, link):
    """Only adopt Omarchy's shared instructions at declared agent entry points."""
    source = ROOT / "ai" / path.relative_to(HOME)
    target = link.parent / os.readlink(link)
    # Let the filesystem interpret ".." through symlinked directories.
    # The final AGENTS.md may itself be a link or not exist yet.
    return (source.is_symlink()
            and source.resolve() == ROOT / "ai/.agents/instructions.md"
            and target.name == "AGENTS.md"
            and target.parent.is_dir() and (HOME / ".agents").is_dir()
            and target.parent.samefile(HOME / ".agents"))


def restore_link(path, target):
    if not path.exists() and not path.is_symlink():
        path.symlink_to(target)


def remove_empty(path):
    try:
        path.rmdir()
    except OSError:
        pass


def remove_created_links(paths, packages):
    for path in paths:
        if owner(path, packages):
            path.unlink()


def restore_file(path, data):
    if data is None:
        path.unlink(missing_ok=True)
    else:
        replace_file(path, data)


def run(args):
    uninstall = args.action == "uninstall"
    preview = args.preview
    packages = args.packages
    other = args.previous
    paths = [HOME / name for name in args.files]
    outgoing = [HOME / name for name in args.old_files]
    dirs = [HOME / name for name in args.dirs]
    outgoing_dirs = [HOME / name for name in args.old_dirs]
    released_packages = packages if uninstall else other
    backups = json.loads(STATE.read_text()) if STATE.exists() else {}
    if not isinstance(backups, dict) or not all(isinstance(v, str) for v in backups.values()):
        raise ValueError(f"Invalid backup records in {STATE}")
    previous = backups.copy()
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    unlink, save, restore = [], [], []
    if (HOME / ".config").is_symlink():
        raise ValueError("Refusing to stow through a symlinked ~/.config")
    # Outgoing-only directories may still be folded by an older Stow run.
    # Unlink those as a unit without creating a replacement or visiting children.
    for directory in dict.fromkeys(dirs + ([] if uninstall else outgoing_dirs)):
        if uninstall or directory not in dirs:
            if owner(directory, released_packages, stale=True):
                unlink.append(directory)
            continue
        if directory.is_symlink():
            if not owner(directory, packages + other, stale=True):
                raise ValueError(f"Unmanaged directory link: {directory}")
            unlink.append(directory)
        elif directory.exists() and not directory.is_dir():
            raise ValueError(f"Expected a directory: {directory}")

    for path in dict.fromkeys(paths + ([] if uninstall else outgoing)):
        # Folded directories will be replaced as a unit. Never traverse them.
        if path.parent.is_symlink():
            continue
        if uninstall or path not in paths:
            if path.is_symlink():
                if not owner(path, released_packages, stale=True):
                    continue
                unlink.append(path)
            elif path.exists():
                continue
            # A user or refresh may already have removed the managed link.
            # Only consume the record when its backup can actually be restored.
            key = str(path.relative_to(HOME))
            suffix = backups.get(key)
            if suffix and suffix.replace("_", "").isdigit():
                backup = path.with_name(path.name + ".backup." + suffix)
                if (omarchy_agent_link(path, backup) if backup.is_symlink() else backup.exists()):
                    restore.append((backup, path))
                    del backups[key]
        elif path.is_symlink():
            if owner(path, packages):
                continue
            if args.action == "omarchy" and omarchy_agent_link(path, path):
                save.append(path)
                continue
            if not owner(path, packages + other, stale=True):
                raise ValueError(f"Unmanaged link at {path} -> {os.readlink(path)}")
            unlink.append(path)
        elif path.exists():
            save.append(path)
    if not uninstall:
        for name in os.environ.get("EXTRA_CONFLICT_FILES", "").split():
            path = HOME / name
            if Path(name).is_absolute() or ".." in path.parts or path == HOME or path.is_symlink():
                raise ValueError(f"Invalid extra backup path: {name}")
            if path.exists() and path not in save:
                if any(p.is_symlink() for p in path.parents) or path in dirs or path in (HOME / ".config", ROOT):
                    raise ValueError(f"Unsafe extra backup path: {name}")
                save.append(path)

    # A default-profile .bashrc is a link. Its real predecessor is restored
    # before the Omarchy config step. Git's include must be detached on exit.
    edits = []
    if uninstall or (args.action == "default" and any(owner(p, other, stale=True) for p in unlink)):
        edits = list(hook_changes(remove=True, skip_bash=not uninstall))
    elif args.action == "omarchy" and args.hooks:
        list(hook_changes(skip_bash=HOME / ".bashrc" in unlink))

    for path in unlink:
        print(f"Remove managed link {path}")
    for path in save:
        print(f"Back up {path} to {path}.backup.{stamp}")
    for source, target in restore:
        print(f"Restore {target} from {source}")
    for path, _, _ in edits:
        print(f"Remove managed include from {path}")
    if not uninstall:
        print("Stow " + " ".join(packages) + f" into {HOME}", flush=True)
    if preview:
        if not uninstall:
            for path in paths:
                if not owner(path, packages):
                    print(f"Link {path}")
        return

    with ExitStack() as undo:
        for path in unlink:
            link = os.readlink(path)
            path.unlink()
            undo.callback(restore_link, path, link)
        for path in save:
            backup = path.with_name(path.name + ".backup." + stamp)
            if backup.exists() or backup.is_symlink():
                raise ValueError(f"Backup already exists: {backup}")
            path.rename(backup)
            undo.callback(backup.rename, path)
            if path in paths:
                backups[str(path.relative_to(HOME))] = stamp
        for backup, path in restore:
            backup.rename(path)
            undo.callback(path.rename, backup)
        if not uninstall:
            for directory in [HOME / ".config"] + dirs:
                if not directory.exists():
                    directory.mkdir()
                    undo.callback(remove_empty, directory)
            # Stow's simulation catches conflicts outside the known target
            # list. Plain -S keeps existing links and real directories intact.
            options = ["-S", "-t", str(HOME), "-d", str(ROOT), "--ignore=^local[.]sh$", *packages]
            subprocess.run(["stow", "-n", *options], check=True)
            undo.callback(remove_created_links, [p for p in paths if not p.is_symlink()], packages)
            subprocess.run(["stow", *options], check=True)
            for path in paths:
                if not owner(path, packages):
                    raise ValueError(f"Missing managed link after Stow: {path}")
        for path, old, new in edits:
            replace_file(path, new)
            undo.callback(restore_file, path, old)
        if previous != backups:
            if backups:
                replace_file(STATE, (json.dumps(backups, indent=2) + "\n").encode())
            else:
                STATE.unlink()
        undo.pop_all()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["default", "omarchy", "uninstall"])
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--hooks", action="store_true")
    for option in ("packages", "previous", "files", "old-files", "dirs", "old-dirs"):
        parser.add_argument("--" + option, nargs="+", required=True)
    try:
        run(parser.parse_args())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"Configuration failed: {error}")

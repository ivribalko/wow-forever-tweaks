#!/usr/bin/env python3
"""Install or update the stable QuestieDB Forever release in a local AddOns folder."""
import argparse
from functools import lru_cache
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import zipfile

REPO = "Questie/QuestieDB"
DEFAULT = Path("/Applications/World of Warcraft/_forever_/Interface/AddOns")
VENDOR = Path(__file__).resolve().parents[1] / "vendor"
TOC = "QuestieDB_Forever.toc"


@lru_cache(maxsize=2)
def download(url):
    return subprocess.check_output([
        "curl", "--proto", "=https", "--fail", "--silent", "--show-error",
        "--location", "--retry", "2", "--max-time", "120", url,
    ])


def version(folder):
    manifest = folder / TOC
    if manifest.is_file():
        for line in manifest.read_text(encoding="utf-8-sig").splitlines():
            if line.startswith("## Version:"):
                return line.split(":", 1)[1].strip().lstrip("v")
    return None


def update(addons, bundled=False):
    target = addons / "QuestieDB"
    if not addons.is_dir():
        raise SystemExit("AddOns folder not found. Pass its path as an argument.")
    if target.is_symlink() or (target.exists() and not version(target)):
        raise SystemExit("Refusing to replace a link or unrecognized QuestieDB installation.")

    release = json.loads(download(f"https://api.github.com/repos/{REPO}/releases/latest"))
    tag = release["tag_name"]
    latest = tag.lstrip("v")
    filename = f"QuestieDB-{latest}-Forever.zip"
    asset = next((a for a in release["assets"] if a["name"] == filename), None)
    if not asset or not (asset.get("digest") or "").startswith("sha256:"):
        raise SystemExit("No verified Forever archive found in the latest release.")
    if not bundled and version(target) == latest:
        print(f"QuestieDB Forever {latest} is current.")
        return

    payload = download(f"https://github.com/{REPO}/releases/download/{tag}/{filename}")
    if "sha256:" + hashlib.sha256(payload).hexdigest() != asset["digest"]:
        raise SystemExit("Archive checksum mismatch. Installation unchanged.")

    # Stage on the same volume so each directory rename is atomic.
    with tempfile.TemporaryDirectory(dir=addons, prefix=".questiedb-") as temp:
        staging = Path(temp)
        archive = staging / filename
        archive.write_bytes(payload)
        with zipfile.ZipFile(archive) as package:
            for entry in package.namelist():
                if not entry.startswith("QuestieDB/") or ".." in entry.split("/") or "\\" in entry:
                    raise SystemExit("Unexpected archive layout. Installation unchanged.")
            package.extractall(staging)
        new = staging / "QuestieDB"
        if version(new) != latest:
            raise SystemExit("Forever manifest version mismatch. Installation unchanged.")
        for line in (new / TOC).read_text(encoding="utf-8-sig").splitlines():
            entry = line.strip().replace(chr(92), "/")
            if entry and not entry.startswith("#") and not (new / entry).is_file():
                raise SystemExit(f"Missing Forever file: {entry}")
        if bundled:
            for filename in ("LICENSE.md", "gpl-3.0.md"):
                if not (new / filename).is_file():
                    raise SystemExit(f"Missing {filename} in the Forever archive.")
            (new / "SOURCE.txt").write_text(
                f"QuestieDB Forever {latest}\n"
                f"Source: https://github.com/{REPO}/tree/{tag}\n"
                f"Archive: {asset['browser_download_url']}\n"
                f"Checksum: {asset['digest']}\n"
            )

        backup = addons / ".QuestieDB-previous"
        if backup.exists() or backup.is_symlink():
            raise SystemExit("An earlier update backup needs review before updating.")
        if target.exists():
            target.rename(backup)
        try:
            new.rename(target)
        except BaseException:
            if backup.exists():
                backup.rename(target)
            raise
        if backup.exists():
            backup.rename(staging / "previous")
    action = "Bundled" if bundled else "Installed"
    print(f"{action} QuestieDB Forever {latest}. SHA-256 verified.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true",
                        help="refresh the tracked package and the local installation")
    parser.add_argument("addons", nargs="?", type=Path, default=DEFAULT,
                        help="Forever AddOns folder (defaults to the standard macOS location)")
    try:
        args = parser.parse_args()
        if args.release:
            VENDOR.mkdir(exist_ok=True)
            update(VENDOR, bundled=True)
        update(args.addons)
    except (OSError, subprocess.CalledProcessError, zipfile.BadZipFile, ValueError) as error:
        raise SystemExit(f"QuestieDB update failed: {error}")

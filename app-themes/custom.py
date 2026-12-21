"""Install a custom theme collection: a git repository with ondara-themes.json at its root.

    custom.py sync [<url>]      fetch the collection and install what it lists
                                (with no URL: the one synced last)
    custom.py remove            remove everything the collection installed

The manifest's themes[] are new themes (custom-<slug>), stored like imported
Omarchy themes in ~/.local/share/ondara/themes/; an entry with "extends" adds
its folder's wallpapers to that theme's ~/.local/share/ondara/backgrounds/<id>/
instead. Its omarchy[] entries are imported like community Omarchy themes.

The repository is cloned with the user's own git setup, so a private one works
over ssh or with a credential helper; git never prompts. Nothing from it runs:
only ondara-themes.json, colors.toml, light.mode and images are read, and a
symlink or a path leaving the clone is refused.

~/.local/share/ondara/collections.json records exactly which themes and
wallpaper files a sync added. The next sync removes the ones no longer listed,
and remove takes them all away; a file or theme that was already there, or that
you added, is never touched. As in omarchy.py, the last line on stdout is a JSON
summary, and stderr carries "ondara-progress {json}" lines.
"""
import fcntl
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse

sys.path.insert(0, str(Path(__file__).resolve().parent))
import omarchy  # noqa: E402

RECORD = omarchy.DATA / "collections.json"
MANIFEST = "ondara-themes.json"
SLUG = re.compile(r"[a-z0-9][a-z0-9-]{0,60}")
THEME_PATH = re.compile(r"themes/([a-z0-9][a-z0-9-]{0,60})")
SCP_URL = re.compile(r"[A-Za-z0-9._][A-Za-z0-9._-]*@[A-Za-z0-9][A-Za-z0-9.-]*:[A-Za-z0-9._~/-]+")
HOST = re.compile(r"[A-Za-z0-9][A-Za-z0-9.:-]*")
CLONE_TIMEOUT = 300


# ---------------------------------------------------------------- the repository

def check_url(url):
    """The collection's URL, or ValueError. Only https, ssh (git@host:path or
    ssh://) and file:// are taken, and an https URL may not carry credentials."""
    url = url.strip() if isinstance(url, str) else ""
    if not url or url.startswith("-") or any(c.isspace() or ord(c) < 32 for c in url):
        raise ValueError("not a git repository URL")
    if SCP_URL.fullmatch(url):
        return url
    parts = urllib.parse.urlsplit(url)
    # A host or user starting with a dash would reach ssh as an option.
    host = parts.hostname if HOST.fullmatch(parts.hostname or "") else None
    if parts.scheme == "https" and host:
        if parts.username or parts.password:
            raise ValueError("keep credentials out of the URL: use ssh or a git credential helper")
        return url
    if parts.scheme == "ssh" and host and not parts.password and not (parts.username or "").startswith("-"):
        return url
    if parts.scheme == "file" and parts.path.startswith("/") and not parts.netloc:
        return url
    raise ValueError("use an https://, ssh:// or git@host:path URL")


def clone(url, into):
    """A shallow clone with the user's git config; git may not prompt for anything,
    and the repository's files are checked out as they are: no filters (Git LFS
    would fetch from wherever the repository says), no submodules, no symlinks."""
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GIT_LFS_SKIP_SMUDGE="1")
    safe = ["-c", "core.symlinks=false", "-c", "filter.lfs.smudge=", "-c", "filter.lfs.process=",
            "-c", "filter.lfs.required=false", "-c", "core.hooksPath=/dev/null"]
    try:
        result = subprocess.run(["git", *safe, "clone", "--depth", "1", "--single-branch", "--no-recurse-submodules",
                                 "--no-tags", "--quiet", "--", url, str(into)],
                                env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                stderr=subprocess.PIPE, text=True, timeout=CLONE_TIMEOUT)
    except FileNotFoundError:
        raise OSError("git is not installed")
    except subprocess.TimeoutExpired:
        raise OSError("git clone took too long")
    if result.returncode != 0:
        lines = [line.strip() for line in result.stderr.splitlines() if line.strip()]
        error = next((line for line in lines if line.startswith("fatal:")), lines[-1] if lines else "git clone failed")
        raise OSError(error.removeprefix("fatal:").strip())


def inside(root, rel):
    """root/rel when every step of it is inside root and none is a symlink, else None."""
    if not isinstance(rel, str) or rel.startswith("/") or "\\" in rel:
        return None
    parts = rel.split("/")
    if any(p in ("", ".", "..") for p in parts):
        return None
    path = root
    for part in parts:
        path = path / part
        if path.is_symlink():
            return None
    real = os.path.realpath(path)
    return path if real == os.path.realpath(root) or real.startswith(os.path.realpath(root) + os.sep) else None


def read_file(root, rel, limit=omarchy.MAX_TEXT):
    path = inside(root, rel)
    if path is None or not path.is_file() or path.stat().st_size > limit:
        return None
    return path.read_bytes()


def read_images(root, folder):
    """The wallpapers in root/folder/backgrounds: [(name, bytes)], checked by their bytes."""
    path = inside(root, folder + "/backgrounds")
    if path is None or not path.is_dir():
        return []
    images = omarchy.Images()
    for entry in sorted(os.scandir(path), key=lambda e: e.name):
        if (entry.is_symlink() or not entry.is_file(follow_symlinks=False) or not omarchy.safe_file_name(entry.name)
                or entry.stat(follow_symlinks=False).st_size > omarchy.MAX_IMAGE
                or images.full(entry.stat(follow_symlinks=False).st_size)):
            continue
        data = Path(entry.path).read_bytes()
        if omarchy.image_ok(entry.name, data):
            images.append((entry.name, data))
    return images


def read_manifest(root):
    data = read_file(root, MANIFEST)
    if data is None:
        raise ValueError(f"no {MANIFEST} at the top of the repository")
    try:
        manifest = json.loads(data)
    except ValueError as error:
        raise ValueError(f"{MANIFEST}: {error}")
    if not isinstance(manifest, dict) or manifest.get("version") != 1:
        raise ValueError(f"{MANIFEST}: version must be 1")
    for key in ("themes", "omarchy"):
        if not isinstance(manifest.get(key, []), list):
            raise ValueError(f"{MANIFEST}: {key} must be a list")
    return manifest


# ---------------------------------------------------------------- what Ondara has

def known_themes():
    """Theme ids an extends entry can name: the bundled themes, and imported ones."""
    here = Path(__file__).resolve().parent
    ids = {p.parent.name for p in here.glob("*/label")}  # the installed extension's app-themes/<id>/
    ids |= {p.parent.name for p in (here.parent / "themes" / "themes").glob("*/colors.toml")}  # a checkout
    ids |= {t["id"] for t in omarchy.installed()}
    return ids


def theme_source(theme_id):
    try:
        return json.loads((omarchy.THEMES / theme_id / "theme.json").read_text()).get("source", "")
    except (OSError, ValueError, AttributeError):
        return None


def read_record():
    try:
        record = json.loads(RECORD.read_text())
    except (OSError, ValueError):
        return {"themes": [], "wallpapers": {}}
    themes = [t for t in record.get("themes", []) if isinstance(t, str) and omarchy.VALID_ID.fullmatch(t)]
    wallpapers = {k: [n for n in v if isinstance(n, str) and omarchy.safe_file_name(n) and "/" not in n]
                  for k, v in (record.get("wallpapers") or {}).items()
                  if isinstance(k, str) and SLUG.fullmatch(k) and isinstance(v, list)}
    return {**record, "themes": themes, "wallpapers": wallpapers}


def write_record(record):
    if not record.get("themes") and not any(record.get("wallpapers", {}).values()):
        RECORD.unlink(missing_ok=True)
        return
    RECORD.parent.mkdir(parents=True, exist_ok=True)
    tmp = RECORD.with_suffix(".tmp")
    tmp.write_text(json.dumps(record, indent=2) + "\n")
    tmp.replace(RECORD)


def add_wallpapers(theme_id, images, owned):
    """Put images in a theme's wallpaper folder. A file already there that the
    collection didn't add is the user's and stays. Returns (names now owned, how many are new)."""
    folder = omarchy.BACKGROUNDS / theme_id
    folder.mkdir(parents=True, exist_ok=True)
    names, new = [], 0
    for name, data in images:
        path = folder / name
        if path.is_symlink() or (path.exists() and (name not in owned or not path.is_file())):
            print(f"{theme_id}/{name}: kept the file already there", file=sys.stderr)
            continue
        if not path.exists():
            new += 1
        if not path.exists() or path.read_bytes() != data:
            tmp = folder / f".{name}.new.{os.getpid()}"
            tmp.write_bytes(data)
            tmp.replace(path)
        names.append(name)
    return names, new


def remove_wallpapers(theme_id, names):
    folder = omarchy.BACKGROUNDS / theme_id
    removed = 0
    for name in names:
        path = folder / name
        if path.is_file() and not path.is_symlink():
            path.unlink()
            removed += 1
    try:
        folder.rmdir()  # only when nothing else is left in it
    except OSError:
        pass
    return removed


# ---------------------------------------------------------------- syncing

def omarchy_entry(item):
    """An omarchy[] item as an omarchy.import_community entry."""
    url = item.get("url") if isinstance(item, dict) else None
    m = omarchy.GITHUB_REPO.fullmatch(url if isinstance(url, str) else "")
    if not m:
        raise ValueError("url is not a GitHub repository URL")
    owner, repo = m.groups()
    path = item.get("path")
    if path is not None and not isinstance(path, str):
        raise ValueError("path must be a string")
    if omarchy.clean_name(item.get("name")):
        label = omarchy.clean_name(item["name"])[:60].strip()
    elif path:
        label = omarchy.display_name(omarchy.slugify(omarchy.repo_subpath(path).replace("/", "-")))
    else:
        label = omarchy.display_name(omarchy.slugify(re.sub(r"(?i)^omarchy-|-theme$|-omarchy$", "", repo)))
    entry = {"url": f"https://github.com/{owner}/{repo}", "name": "Omarchy " + label,
             "id": f"omarchy-community-{omarchy.slugify(label)}", "owner": owner}
    if isinstance(item.get("ref"), str) and item["ref"]:
        entry["ref"] = item["ref"]
    if path:
        entry["path"] = path
    return entry


def sync(url):
    old = read_record()
    url = check_url(url or old.get("url", ""))
    omarchy.progress(0, 1, "Custom themes", "Fetching the collection…")
    omarchy.CACHE.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="custom-themes.", dir=omarchy.CACHE))
    try:
        root = work / "repo"
        clone(url, root)
        manifest = read_manifest(root)
        return install(url, root, manifest, old)
    finally:
        shutil.rmtree(work, ignore_errors=True)


def install(url, root, manifest, old):
    themes = [t for t in manifest.get("themes", []) if isinstance(t, dict)]
    community = [t for t in manifest.get("omarchy", []) if isinstance(t, dict)]
    total = len(themes) + len(community)
    label = omarchy.clean_name(manifest.get("name")) or "Custom themes"
    owned_themes, owned_walls = set(old["themes"]), old["wallpapers"]
    record = {"url": url, "name": label, "synced": int(time.time()), "themes": [], "wallpapers": {}}
    imported, failed, listed = [], [], set()
    added_walls = 0

    def fail(name, error):
        failed.append({"name": name, "error": str(error)})
        print(f"{name}: {error}", file=sys.stderr)

    def done(theme_id):
        if theme_id not in record["themes"]:
            record["themes"].append(theme_id)
        imported.append(theme_id)

    try:
        # New themes first, so an extends entry can name one.
        news = [t for t in themes if not t.get("extends")]
        extends = [t for t in themes if t.get("extends")]
        for i, item in enumerate(news + extends):
            m = THEME_PATH.fullmatch(item.get("path", "") if isinstance(item.get("path"), str) else "")
            name = omarchy.clean_name(item.get("name")) or None
            if not m:
                fail(str(item.get("path")), "path must be themes/<slug>")
                continue
            slug = m[1]
            if item.get("extends"):
                target = item["extends"]
                omarchy.progress(i, total, str(target), "Adding wallpapers…")
                if not isinstance(target, str) or not SLUG.fullmatch(target) or target not in known_themes():
                    fail(item["path"], f"extends {target!r}, which isn't an Ondara theme")
                    continue
                listed.add(target)
                names, new = add_wallpapers(target, read_images(root, item["path"]), set(owned_walls.get(target, [])))
                added_walls += new
                record["wallpapers"].setdefault(target, [])
                record["wallpapers"][target] += [n for n in names if n not in record["wallpapers"][target]]
                continue
            theme_id = f"custom-{slug}"
            name = (name or omarchy.display_name(slug))[:80]
            omarchy.progress(i, total, name, "Installing…")
            if theme_id in listed:
                fail(name, f"{item['path']} is listed twice")
                continue
            listed.add(theme_id)
            try:
                colors = read_file(root, item["path"] + "/colors.toml")
                if colors is None:
                    raise ValueError("no colors.toml")
                light = inside(root, item["path"] + "/light.mode")
                values = omarchy.clean_values(omarchy.parse_colors_toml(colors.decode("utf-8", "replace")),
                                              light is not None and light.is_file())
                omarchy.store_theme(theme_id, name, url, values, [])
                done(theme_id)
                names, new = add_wallpapers(theme_id, read_images(root, item["path"]), set(owned_walls.get(theme_id, [])))
                added_walls += new
                if names:
                    record["wallpapers"][theme_id] = names
                print(f"Installed {name}", file=sys.stderr)
            except (OSError, ValueError) as error:
                fail(name, error)

        for j, item in enumerate(community):
            try:
                entry = omarchy_entry(item)
            except ValueError as error:
                fail(str(item.get("name") or item.get("url")), error)
                continue
            omarchy.progress(len(themes) + j, total, entry["name"], "Downloading…")
            theme_id = entry["id"]
            if theme_id not in owned_themes and (omarchy.THEMES / theme_id).exists():
                # Already installed some other way: the same repository is left as it is;
                # a different one with the same name gets the owner in its id.
                if (theme_source(theme_id) or "").lower().startswith(entry["url"].lower()):
                    listed.add(theme_id)
                    print(f"{entry['name']}: already installed", file=sys.stderr)
                    continue
                theme_id = entry["id"] = f"omarchy-community-{omarchy.slugify(entry['owner'])}-{omarchy.slugify(entry['name'][8:])}"
                if theme_id not in owned_themes and (omarchy.THEMES / theme_id).exists():
                    listed.add(theme_id)
                    print(f"{entry['name']}: already installed", file=sys.stderr)
                    continue
            if theme_id in listed:
                fail(entry["name"], "listed twice")
                continue
            listed.add(theme_id)
            try:
                omarchy.import_community(entry, lambda text, j=j, entry=entry:
                                         omarchy.progress(len(themes) + j, total, entry["name"], text))
                done(theme_id)
                print(f"Imported {entry['name']}", file=sys.stderr)
            except (OSError, ValueError, KeyError, omarchy.tarfile.TarError, EOFError) as error:
                fail(entry["name"], error)
    except BaseException:
        # Whatever was added stays recorded, so a later sync or remove can find it.
        record["themes"] = sorted(set(record["themes"]) | owned_themes)
        for theme_id, names in owned_walls.items():
            record["wallpapers"][theme_id] = sorted(set(record["wallpapers"].get(theme_id, [])) | set(names))
        write_record(record)
        raise

    # A theme from last time that is still listed but failed now keeps last time's copy.
    for theme_id in (owned_themes & listed) - set(imported):
        if (omarchy.THEMES / theme_id).is_dir():
            record["themes"].append(theme_id)
            record["wallpapers"][theme_id] = owned_walls.get(theme_id, [])
    # What the last sync added and this manifest no longer lists goes.
    gone = sorted(owned_themes - set(record["themes"]))
    removed = omarchy.uninstall(gone)["removed"] if gone else []
    record["themes"] = sorted(set(record["themes"]))
    removed_walls = 0
    for theme_id, names in owned_walls.items():
        stale = set(names) - set(record["wallpapers"].get(theme_id, []))
        if theme_id not in removed and stale:
            removed_walls += remove_wallpapers(theme_id, sorted(stale))
    record["wallpapers"] = {k: sorted(v) for k, v in record["wallpapers"].items() if v}
    write_record(record)
    return {"name": label, "imported": imported, "wallpapers": added_walls, "removed": removed,
            "removed_wallpapers": removed_walls, "failed": failed}


def remove():
    record = read_record()
    removed = omarchy.uninstall(record["themes"])["removed"] if record["themes"] else []
    walls = sum(remove_wallpapers(theme_id, names) for theme_id, names in record["wallpapers"].items()
                if theme_id not in removed)
    RECORD.unlink(missing_ok=True)
    return {"removed": removed, "removed_wallpapers": walls}


def main():
    args = sys.argv[1:]
    if not args or args[0] not in ("sync", "remove") or len(args) > (2 if args[0] == "sync" else 1):
        sys.exit(__doc__)
    omarchy.STATE.mkdir(parents=True, exist_ok=True)
    # The same lock as omarchy.py: both write the imported themes.
    with (omarchy.STATE / "omarchy-import.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            out = sync(args[1] if len(args) > 1 else None) if args[0] == "sync" else remove()
        except (OSError, ValueError) as error:
            print(f"Custom themes: {error}", file=sys.stderr)
            sys.exit(1)
        print(json.dumps(out))


if __name__ == "__main__":
    main()

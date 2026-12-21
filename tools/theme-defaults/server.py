#!/usr/bin/env python3
"""Browse the ondara-themes wallpapers and pick the one each theme starts on.

A local web page over the themes/ submodule. Choosing a wallpaper writes the
theme's `wallpaper = "..."` line in themes/themes/<id>/colors.toml (clearing it
removes the line, so the theme starts on its first wallpaper by name). Nothing
is committed here: tools/theme-defaults/release.sh does that.

Usage: tools/theme-defaults/server.py [--port 8765] [--no-open]
Thumbnails need Pillow (python3-pil); without it the page loads full images.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import threading
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parents[2]
SUBMODULE = ROOT / "themes"
THEMES = SUBMODULE / "themes"
HERE = Path(__file__).resolve().parent
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "ondara" / "theme-defaults"
IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp"}
THUMB_WIDTH = 480
LINE = re.compile(r'^\s*([a-z][a-z0-9_]*)\s*=\s*"([^"]*)"')
WALLPAPER_LINE = re.compile(r'^\s*wallpaper\s*=')
# A theme is a folder name in themes/, never a path.
THEME = re.compile(r"[a-z0-9][a-z0-9-]*")

try:
    from PIL import Image
except ImportError:  # thumbnails fall back to the originals
    Image = None

write_lock = threading.Lock()


def parse(text: str) -> dict[str, str]:
    values = {}
    for line in text.splitlines():
        m = LINE.match(line)
        if m:
            values[m[1]] = m[2]
    return values


def committed_wallpaper(theme: str) -> str | None:
    """The wallpaper key at the submodule's HEAD, to show what changed."""
    try:
        text = subprocess.run(
            ["git", "-C", str(SUBMODULE), "show", f"HEAD:themes/{theme}/colors.toml"],
            capture_output=True, text=True, check=True).stdout
    except subprocess.CalledProcessError:
        return None
    return parse(text).get("wallpaper")


def backgrounds(theme: str) -> list[str]:
    folder = THEMES / theme / "backgrounds"
    if not folder.is_dir():
        return []
    return sorted(p.name for p in folder.iterdir() if p.suffix.lower() in IMAGE_EXT)


def theme_list() -> list[dict]:
    out = []
    for folder in sorted(p for p in THEMES.iterdir() if (p / "colors.toml").is_file()):
        values = parse((folder / "colors.toml").read_text())
        files = backgrounds(folder.name)
        current = values.get("wallpaper")
        out.append({
            "id": folder.name,
            "name": values.get("name", folder.name),
            "mode": values.get("mode", "dark"),
            "palette": {k: v for k, v in values.items() if v.startswith("#")},
            "wallpaper": current,
            "effective": current if current in files else (files[0] if files else None),
            "committed": committed_wallpaper(folder.name),
            "backgrounds": files,
        })
    return out


def set_wallpaper(theme: str, wallpaper: str | None) -> None:
    if not isinstance(theme, str) or not THEME.fullmatch(theme):
        raise ValueError("no such theme")
    colors = THEMES / theme / "colors.toml"
    if not colors.is_file():
        raise ValueError(f"no theme {theme}")
    if wallpaper is not None and (not isinstance(wallpaper, str) or wallpaper not in backgrounds(theme)):
        raise ValueError(f"{wallpaper} is not in {theme}/backgrounds/")
    if wallpaper and not re.fullmatch(r'[^"\\\x00-\x1f]+', wallpaper):
        raise ValueError(f"{wallpaper!r} can't be written in colors.toml")
    with write_lock:
        lines = colors.read_text().splitlines(keepends=True)
        new = f'wallpaper = "{wallpaper}"\n' if wallpaper else None
        idx = next((i for i, l in enumerate(lines) if WALLPAPER_LINE.match(l)), None)
        if idx is not None:
            if new:
                lines[idx] = new
            else:
                del lines[idx]
        elif new:
            # Keep the house order: name, mode, wallpaper, then the colors.
            after = max((i for i, l in enumerate(lines) if re.match(r'^\s*(name|mode)\s*=', l)), default=-1)
            lines.insert(after + 1, new)
        colors.write_text("".join(lines))


def pending() -> list[dict]:
    """colors.toml files whose wallpaper differs from HEAD, plus any other dirt."""
    status = subprocess.run(["git", "-C", str(SUBMODULE), "status", "--porcelain"],
                            capture_output=True, text=True).stdout.splitlines()
    out = []
    for line in status:
        path = line[3:]
        m = re.fullmatch(r"themes/([^/]+)/colors\.toml", path)
        if m:
            theme = m[1]
            now = parse((THEMES / theme / "colors.toml").read_text()).get("wallpaper")
            out.append({"path": path, "theme": theme, "from": committed_wallpaper(theme), "to": now})
        else:
            out.append({"path": path, "other": True})
    return out


def thumbnail(path: Path) -> tuple[bytes, str]:
    if Image is None:
        return path.read_bytes(), mime(path)
    st = path.stat()
    key = hashlib.sha1(f"{path}:{st.st_mtime_ns}:{st.st_size}:{THUMB_WIDTH}".encode()).hexdigest()
    cached = CACHE / f"{key}.jpg"
    if cached.is_file():
        return cached.read_bytes(), "image/jpeg"
    with Image.open(path) as img:
        img = img.convert("RGB")
        img.thumbnail((THUMB_WIDTH, THUMB_WIDTH * 2))
        buf = io.BytesIO()
        img.save(buf, "JPEG", quality=82)
    CACHE.mkdir(parents=True, exist_ok=True)
    cached.write_bytes(buf.getvalue())
    return buf.getvalue(), "image/jpeg"


def mime(path: Path) -> str:
    return {".png": "image/png", ".webp": "image/webp"}.get(path.suffix.lower(), "image/jpeg")


def image_path(theme: str, name: str) -> Path:
    if not THEME.fullmatch(theme):
        raise FileNotFoundError(theme)
    path = (THEMES / theme / "backgrounds" / name).resolve()
    if path.parent != (THEMES / theme / "backgrounds").resolve() or not path.is_file():
        raise FileNotFoundError(name)
    return path


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):  # quiet
        pass

    def send(self, body: bytes, ctype: str, status=HTTPStatus.OK, cache=False):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "max-age=3600" if cache else "no-store")
        self.end_headers()
        self.wfile.write(body)

    def json(self, data, status=HTTPStatus.OK):
        self.send(json.dumps(data).encode(), "application/json", status)

    def local(self) -> bool:
        """Whether the request is this page talking to this server: not another
        site's page (Origin), nor another name pointed at 127.0.0.1 (Host)."""
        hosts = {f"{name}:{self.server.server_port}" for name in ("127.0.0.1", "localhost")}
        origin = self.headers.get("Origin")
        if self.headers.get("Host") in hosts and (origin is None or origin in {"http://" + h for h in hosts}):
            return True
        self.send(b"forbidden", "text/plain", HTTPStatus.FORBIDDEN)
        return False

    def do_GET(self):
        if not self.local():
            return
        parts = [unquote(p) for p in urlparse(self.path).path.split("/") if p]
        try:
            if not parts:
                self.send((HERE / "index.html").read_bytes(), "text/html; charset=utf-8")
            elif parts == ["api", "themes"]:
                self.json({"themes": theme_list(), "pending": pending(),
                           "version": (SUBMODULE / "VERSION").read_text().strip(),
                           "thumbs": Image is not None})
            elif parts == ["api", "pending"]:
                self.json(pending())
            elif len(parts) == 3 and parts[0] in ("thumb", "full"):
                path = image_path(parts[1], parts[2])
                body, ctype = thumbnail(path) if parts[0] == "thumb" else (path.read_bytes(), mime(path))
                self.send(body, ctype, cache=True)
            else:
                self.send(b"not found", "text/plain", HTTPStatus.NOT_FOUND)
        except FileNotFoundError:
            self.send(b"not found", "text/plain", HTTPStatus.NOT_FOUND)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def do_POST(self):
        if not self.local():
            return
        if urlparse(self.path).path != "/api/default":
            return self.send(b"not found", "text/plain", HTTPStatus.NOT_FOUND)
        # Only the page's own fetch sends JSON; another site's form can't.
        if self.headers.get("Content-Type", "").split(";")[0].strip() != "application/json":
            return self.send(b"send JSON", "text/plain", HTTPStatus.UNSUPPORTED_MEDIA_TYPE)
        try:
            length = int(self.headers.get("Content-Length", 0))
            if not 0 < length <= 4096:
                raise ValueError("bad request")
            data = json.loads(self.rfile.read(length))
            if not isinstance(data, dict):
                raise ValueError("bad request")
            set_wallpaper(data["theme"], data.get("wallpaper"))
            self.json({"ok": True, "pending": pending()})
        except (ValueError, KeyError) as e:
            self.json({"ok": False, "error": str(e)}, HTTPStatus.BAD_REQUEST)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-open", action="store_true", help="don't open a browser")
    args = ap.parse_args()
    if not THEMES.is_dir():
        sys.exit("no themes/ submodule. Run: git submodule update --init themes")
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = f"http://127.0.0.1:{args.port}/"
    print(f"Theme defaults: {url}  (Ctrl+C to stop)")
    if Image is None:
        print("Pillow isn't installed, so the page loads full-size wallpapers (slow). Install python3-pil for thumbnails.")
    if not args.no_open:
        threading.Timer(0.3, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()

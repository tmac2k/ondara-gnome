#!/usr/bin/env bash
# Take marketing screenshots of every theme in a headless GNOME Shell.
#
# Nothing opens on screen, and nothing touches your own session: the shell
# runs on its own D-Bus session with a throwaway HOME, XDG folders (so its own
# dconf database too), runtime folder and TMPDIR, and the built extension is
# copied in. Your fonts and the repo's theme wallpapers are linked in
# read-only. App theming runs for real against the throwaway config, so
# Ghostty and Neovim wear each theme; pkill, pgrep and code are replaced by
# stand-ins that only reach this session's own processes.
#
# For each theme it saves, under the output folder:
#   <theme>/desktop.png   an empty workspace: wallpaper, top bar, dock
#   <theme>/windows.png   Files and Ghostty (Neovim) tiled by Ondara
#   <theme>/menu.png      the Super menu open on its home page
# and once, in the first theme:
#   menu-themes.png, menu-keybinds.png, overview.png
#
# Usage: scripts/screenshots.sh [options]
#   --out DIR        where to save (default: screenshots/, gitignored)
#   --size WxH       virtual monitor size (default: 1920x1080)
#   --themes LIST    comma-separated theme ids (default: every bundled theme)
#   --background THEME=FILE
#                    start THEME on this wallpaper from its backgrounds folder
#                    instead of its default (repeat for more themes)
#   --no-apps        skip the windows shots and don't open any apps
#   --no-dock        don't turn on the Ubuntu dock
#   --no-build       use build/ as it is instead of rebuilding
#   --keep           keep the temporary data folders, and print where they are
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UUID=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["uuid"])' "$ROOT/metadata.json")
HELPER_UUID="ondara-capture@local"
DOCK_UUID="ubuntu-dock@ubuntu.com"

# ---------------------------------------------------------------------------
# Inside the private D-Bus session: run the shell and drive it.
# ---------------------------------------------------------------------------
if [ "${1:-}" = "--inner" ]; then
    log() { printf '[screenshots] %s\n' "$*" >&3; }

    shell_eval() {
        gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
            --method org.gnome.Shell.Eval "$1" 2>/dev/null
    }
    # Run JS in the shell; fail loudly if it throws.
    js() {
        local out
        out=$(shell_eval "$1") || { log "Eval failed: $1"; return 1; }
        case "$out" in
            "(true,"*) ;;
            *) log "JS error: $out"; log "  in: $1"; return 1 ;;
        esac
    }
    shot() {
        mkdir -p "$(dirname "$1")"
        gdbus call --session --dest org.gnome.Shell.Screenshot \
            --object-path /org/gnome/Shell/Screenshot \
            --method org.gnome.Shell.Screenshot.Screenshot false false "$1" >/dev/null
        log "saved ${1#"$OUT"/}"
    }
    settle() { sleep "${1:-1.5}"; }

    MENU="Main.extensionManager.lookup('$UUID').stateObj._manager._menu._menu"
    workspace() {
        js "global.workspace_manager.get_workspace_by_index($1).activate(global.get_current_time())"
    }

    gsettings set org.gnome.shell disable-user-extensions false
    gsettings set org.gnome.shell welcome-dialog-last-shown-version '999'
    exts="['$UUID', '$HELPER_UUID']"
    [ "$DOCK" = 1 ] && exts="['$UUID', '$HELPER_UUID', '$DOCK_UUID']"
    gsettings set org.gnome.shell enabled-extensions "$exts"
    gsettings set org.gnome.desktop.interface enable-hot-corners false
    gsettings set org.gnome.desktop.notifications show-banners false
    gsettings set org.gnome.desktop.screensaver lock-enabled false
    gsettings set org.gnome.desktop.session idle-delay 0
    # Ondara only recolors the Files folders on top of Adwaita (Ubuntu ships Yaru).
    gsettings set org.gnome.desktop.interface icon-theme 'Adwaita'
    if [ "$DOCK" = 1 ]; then
        gsettings set org.gnome.shell.extensions.dash-to-dock show-mounts false 2>/dev/null || true
        gsettings set org.gnome.shell.extensions.dash-to-dock show-trash false 2>/dev/null || true
    fi

    if [ -n "$BACKGROUNDS" ]; then
        gsettings --schemadir "$XDG_DATA_HOME/gnome-shell/extensions/$UUID/schemas" \
            set org.gnome.shell.extensions.ondara theme-backgrounds "{$BACKGROUNDS}"
    fi

    gnome-shell --headless --virtual-monitor "$SIZE" >"$WORK/shell.log" 2>&1 &
    SHELL_PID=$!
    trap 'kill $SHELL_PID 2>/dev/null; wait $SHELL_PID 2>/dev/null' EXIT

    log "waiting for GNOME Shell"
    for _ in $(seq 120); do
        kill -0 $SHELL_PID 2>/dev/null || { log "GNOME Shell exited; see $WORK/shell.log"; tail -20 "$WORK/shell.log" >&3; exit 1; }
        out=$(shell_eval "Main.layoutManager._startingUp === false && !!Main.extensionManager.lookup('$UUID')?.stateObj?._manager") || out=""
        [ "$out" = "(true, 'true')" ] && break
        sleep 0.5
    done
    [ "$out" = "(true, 'true')" ] || { log "GNOME Shell never became ready (last: $out); see $WORK/shell.log"; exit 1; }
    js "Main.overview.hide()"
    settle 2

    if [ "$APPS" = 1 ]; then
        log "opening apps"
        workspace 0
        js "Shell.AppSystem.get_default().lookup_app('org.gnome.Nautilus.desktop')?.app_info.launch_uris(['file://$HOME'], global.create_app_launch_context(0, -1))"
        settle 3
        if command -v ghostty >/dev/null; then
            editor=""
            command -v nvim >/dev/null && editor="-e nvim src/ui/menu.ts"
            js "GLib.spawn_command_line_async('ghostty --gtk-single-instance=false --working-directory=$HOME/Projects/ondara $editor')"
            settle 4
        fi
    fi

    first=1
    IFS=, read -r -a theme_list <<<"$THEMES"
    for theme in "${theme_list[@]}"; do
        log "theme $theme"
        gsettings --schemadir "$XDG_DATA_HOME/gnome-shell/extensions/$UUID/schemas" \
            set org.gnome.shell.extensions.ondara theme "$theme"
        settle 3

        if [ "$APPS" = 1 ]; then
            workspace 0
            settle 1.5
            shot "$OUT/$theme/windows.png"
        fi

        workspace 1
        settle 1.5
        shot "$OUT/$theme/desktop.png"

        js "$MENU.open(null)"
        settle 1
        shot "$OUT/$theme/menu.png"

        if [ "$first" = 1 ]; then
            js "$MENU.open('appearance/themes')"
            settle 1
            shot "$OUT/menu-themes.png"
            js "$MENU.open('keybinds')"
            settle 1
            shot "$OUT/menu-keybinds.png"
            js "$MENU.close()"
            settle 0.5
            [ "$APPS" = 1 ] && { workspace 0; settle 1.5; }
            js "Main.overview.show()"
            settle 2
            shot "$OUT/overview.png"
            js "Main.overview.hide()"
            settle 1.5
            first=0
        fi
        js "$MENU.close()"
        settle 0.5
    done
    log "done: $OUT"
    exit 0
fi

# ---------------------------------------------------------------------------
# Outside: parse options, build, set up the private folders, start the session.
# ---------------------------------------------------------------------------
OUT="$ROOT/screenshots"
SIZE=1920x1080
THEMES=""
BACKGROUNDS=""
APPS=1
DOCK=1
BUILD=1
KEEP=0
while [ $# -gt 0 ]; do
    case "$1" in
        --out) OUT="$(realpath -m "$2")"; shift 2 ;;
        --size) SIZE="$2"; shift 2 ;;
        --themes) THEMES="$2"; shift 2 ;;
        --background)
            [[ "$2" == ?*=?* ]] || { echo "--background wants THEME=FILE" >&2; exit 2; }
            BACKGROUNDS+="${BACKGROUNDS:+, }'${2%%=*}': '${2#*=}'"; shift 2 ;;
        --no-apps) APPS=0; shift ;;
        --no-dock) DOCK=0; shift ;;
        --no-build) BUILD=0; shift ;;
        --keep) KEEP=1; shift ;;
        -h|--help) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

if [ "$BUILD" = 1 ]; then
    "$ROOT/scripts/build.sh" >/dev/null
fi
[ -f "$ROOT/build/extension.js" ] || { echo "No build/ yet; run without --no-build." >&2; exit 1; }

if [ -z "$THEMES" ]; then
    THEMES=$(node --input-type=module -e "
        import {BUNDLED_THEMES} from '$ROOT/build/core/menu/bundled-themes.js';
        console.log(BUNDLED_THEMES.map(t => t.id).join(','));")
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/ondara-screenshots.XXXXXX")
if [ "$KEEP" = 1 ]; then
    echo "Temporary folders: $WORK" >&2
else
    trap 'rm -rf "$WORK"' EXIT
fi
DATA="$WORK/data"
mkdir -p "$DATA/gnome-shell/extensions" "$DATA/ondara/backgrounds" "$WORK/config" "$WORK/cache" "$WORK/state"

# The extension, copied so the session can't write into your install.
cp -r "$ROOT/build" "$DATA/gnome-shell/extensions/$UUID"

# A tiny helper that turns on unsafe mode, which lets this script call
# org.gnome.Shell.Eval and org.gnome.Shell.Screenshot. Only this session loads it.
HELPER="$DATA/gnome-shell/extensions/$HELPER_UUID"
mkdir -p "$HELPER"
SHELL_MAJOR=$(gnome-shell --version | sed -E 's/[^0-9]*([0-9]+).*/\1/')
cat >"$HELPER/metadata.json" <<EOF
{"uuid": "$HELPER_UUID", "name": "Ondara capture helper", "description": "Unsafe mode for scripted screenshots", "shell-version": ["$SHELL_MAJOR"]}
EOF
cat >"$HELPER/extension.js" <<'EOF'
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
export default class CaptureHelper extends Extension {
    enable() { global.context.unsafe_mode = true; }
    disable() { global.context.unsafe_mode = false; }
}
EOF

# Theme wallpapers straight from the repo, and your fonts, read-only links.
for dir in "$ROOT"/themes/themes/*/backgrounds; do
    ln -s "$dir" "$DATA/ondara/backgrounds/$(basename "$(dirname "$dir")")"
done
[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/fonts" ] && ln -s "${XDG_DATA_HOME:-$HOME/.local/share}/fonts" "$DATA/fonts"

# A throwaway home, with tidy folders for Files to show.
mkdir -p "$WORK/home"/{Desktop,Documents,Downloads,Music,Pictures,Projects,Videos}
mkdir -p "$WORK/runtime" "$WORK/tmp" "$WORK/bin" "$WORK/home/Projects/ondara/src/ui"
cp "$ROOT/src/ui/menu.ts" "$WORK/home/Projects/ondara/src/ui/"   # for Neovim to show
chmod 700 "$WORK/runtime"

# Stand-ins on PATH: the app-theme helper signals Ghostty and btop to reload,
# and these pkill and pgrep only reach this session's processes. VS Code's CLI
# would install into a VS Code that isn't here, so it does nothing.
ln -s "$ROOT/scripts/screenshots-pgrep.sh" "$WORK/bin/pgrep"
ln -s "$ROOT/scripts/screenshots-pgrep.sh" "$WORK/bin/pkill"
printf '#!/bin/sh\nexit 0\n' >"$WORK/bin/code"
chmod +x "$WORK/bin/code"

mkdir -p "$OUT"
echo "Saving screenshots to $OUT" >&2

export OUT SIZE THEMES BACKGROUNDS APPS DOCK WORK ROOT
export HOME="$WORK/home" TMPDIR="$WORK/tmp" XDG_RUNTIME_DIR="$WORK/runtime" PATH="$WORK/bin:$PATH"
export XDG_DATA_HOME="$DATA" XDG_CONFIG_HOME="$WORK/config" XDG_CACHE_HOME="$WORK/cache" XDG_STATE_HOME="$WORK/state"
export ONDARA_SCREENSHOT_SESSION="$WORK"
# Keep your disks out of Files and the dock, and gvfs out of the session: its
# network browsing starts wsdd, which AppArmor shields from the cleanup below.
export GVFS_REMOTE_VOLUME_MONITOR_IGNORE=1 GIO_USE_VFS=local
unset DISPLAY WAYLAND_DISPLAY DCONF_PROFILE ONDARA_DISABLE_APP_THEMES DBUS_SESSION_BUS_ADDRESS

# The session's own chatter (portals, apps, the shell) goes to a log; progress goes to stderr.
status=0
dbus-run-session -- "$0" --inner 3>&2 >"$WORK/session.log" 2>&1 || status=$?
# Services the session started (gvfs and friends) can outlive its bus.
"$WORK/bin/pkill" -TERM -u "$(id -u)" . 2>/dev/null || true
if [ "$status" != 0 ]; then
    echo "Screenshots failed. Last lines of the session log:" >&2
    tail -15 "$WORK/session.log" >&2
    [ "$KEEP" = 1 ] || echo "Run again with --keep to look at $WORK/session.log and shell.log." >&2
    exit 1
fi

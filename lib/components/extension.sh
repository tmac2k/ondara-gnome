#!/usr/bin/env bash
# The Ondara extension: Node.js to build it, the build, the install into the
# user's extensions folder, and turning off other tiling extensions.
# Each function is one installer step: it prints to the log and returns its
# own failures (see step in lib/tui.sh).

UUID=$(python3 -c 'import json; print(json.load(open("metadata.json"))["uuid"])')
ONDARA_VERSION=$(python3 -c 'import json; print(json.load(open("metadata.json")).get("version-name", ""))')
EXT_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"
DEST="$EXT_ROOT/$UUID"
DATA_ROOTS=("${XDG_DATA_HOME:-$HOME/.local/share}" /usr/local/share /usr/share)

# ---- Node.js (only needed to compile the TypeScript sources) ----
# When there is no Node.js 18 or newer, Node.js 22 from nodejs.org goes in
# ~/.cache/ondara/node, after checking it against the SHA-256 pinned here (from
# that release's SHASUMS256.txt). It is only for building: nothing else uses
# it, it isn't on your PATH, and it needs no sudo.

NODE_LINE=22
NODE_VERSION=22.24.0
NODE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}/ondara/node"
if [ -x "$NODE_HOME/bin/node" ]; then export PATH="$NODE_HOME/bin:$PATH"; fi

node_ok() {
    command -v node >/dev/null && command -v npm >/dev/null &&
        [ "$(node -p 'parseInt(process.versions.node)')" -ge 18 ]
}

# Node.js's name for this machine's architecture.
node_arch() {
    case "$(uname -m)" in
        x86_64) echo x64 ;;
        aarch64|arm64) echo arm64 ;;
        armv7l) echo armv7l ;;
        ppc64le|s390x) uname -m ;;
        *) return 1 ;;
    esac
}

# The SHA-256 of node-v$NODE_VERSION-linux-<arch>.tar.gz.
node_sha256() {
    case "$1" in
        x64) echo 041b90ba23e6cdf953295aa9eb437e4eba1e161eb492d52b63c1860ae428a463 ;;
        arm64) echo c43161714546e5d65752727747aa2cec49248b03429bc26d406a8c1b097cee85 ;;
        armv7l) echo 3346a150f211a3213997c5c7343d025fb530323974a9e12c904cbf15d57e5d2e ;;
        ppc64le) echo 85b8f0e7759489f1ad0c8cfb450bb6d3758c4da097894e3f6af89a8fef3c0eb9 ;;
        s390x) echo 764eb5c7bb56174674cc8a304edabad7a4fc933aa2701efafb7f42a8ef04a88a ;;
        *) return 1 ;;
    esac
}

install_node() {
    local arch sum
    arch=$(node_arch) && sum=$(node_sha256 "$arch") ||
        { echo "TODO: nodejs.org has no Node.js for $(uname -m): install Node.js 18 or newer, then run install.sh again."; return 1; }
    mkdir -p "$(dirname "$NODE_HOME")" || return 1
    unpack_release "$NODE_HOME" "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-$arch.tar.gz" "$sum" || return 1
    export PATH="$NODE_HOME/bin:$PATH"
    node_ok || { echo "Node.js from nodejs.org doesn't run here"; return 1; }
    echo "Node.js $(node --version) is in $(short_path "$NODE_HOME"), for building Ondara"
}

# ---- Build and install ----

build_ondara() {
    if [ ! -d node_modules ]; then
        echo "Installing build dependencies (npm ci)..."
        # No package's install script: the build only needs the TypeScript compiler.
        npm ci --ignore-scripts --no-audit --no-fund || return 1
    fi
    scripts/build.sh
}

extension_installed() {
    local root
    for root in "${DATA_ROOTS[@]}"; do
        [ -d "$root/gnome-shell/extensions/$1" ] && return 0
    done
    return 1
}

# Add an extension to GNOME's enabled list. Editing the setting directly
# works even before the running shell knows about a brand-new extension
# (`gnome-extensions enable` would fail then); it takes effect at next login.
# It also comes off disabled-extensions, which wins over enabled-extensions:
# an extension the user once turned off would otherwise stay off.
# Fails when the extension was already enabled or the lists can't be written.
enable_extension() {
    local now off new
    off=$(gsettings get org.gnome.shell disabled-extensions 2>/dev/null || echo "@as []")
    if grep -qF "'$1'" <<< "$off"; then
        new=$(python3 - "$off" "$1" <<'PY'
import ast, sys
raw, uuid = sys.argv[1], sys.argv[2]
items = ast.literal_eval(raw.removeprefix('@as ').strip() or '[]')
print(repr([u for u in items if u != uuid]))
PY
)
        gsettings set org.gnome.shell disabled-extensions "$new" 2>/dev/null || return 1
        off=removed
    fi
    now=$(gsettings get org.gnome.shell enabled-extensions 2>/dev/null || echo "@as []")
    if grep -qF "'$1'" <<< "$now"; then [ "$off" = removed ]; return; fi
    new=$(python3 - "$now" "$1" <<'PY'
import ast, sys
raw, uuid = sys.argv[1], sys.argv[2]
items = ast.literal_eval(raw.removeprefix('@as ').strip() or '[]')
print(repr([*items, uuid]))
PY
)
    gsettings set org.gnome.shell enabled-extensions "$new" 2>/dev/null
}

install_ondara() {
    local stage updating=false
    [ -d "$DEST" ] && updating=true
    # Copy next to the old version, then swap, so a failed copy never leaves a
    # half-installed extension behind.
    mkdir -p "$EXT_ROOT" || return 1
    stage="$DEST.new.$$"
    rm -rf "$stage"
    cp -r build/. "$stage/" || { rm -rf "$stage"; return 1; }
    rm -rf "$DEST" && mv "$stage" "$DEST" || return 1
    if $updating; then echo "Updated $DEST"; else echo "Installed to $DEST"; fi

    if enable_extension "$UUID"; then echo "Enabled $UUID"; fi

    # After GNOME Shell crashes, gnome-session turns every user extension off with
    # this switch and never turns it back on, so Ondara would stay dead no matter
    # how often it is reinstalled.
    if [ "$(gsettings get org.gnome.shell disable-user-extensions 2>/dev/null)" = "true" ]; then
        if gsettings set org.gnome.shell disable-user-extensions false 2>/dev/null; then
            echo "Turned user extensions back on (GNOME had switched them all off after a shell crash)"
        else
            echo "TODO: GNOME has all user extensions switched off: turn them on in the Extensions app."
        fi
    fi
}

# ---- Other tiling extensions ----

# Extensions that also tile windows and grab the same shortcuts.
CONFLICTING=(
    tiling-assistant@ubuntu.com
    tiling-assistant@leleat-on-github
    forge@jmmaranan.com
    pop-shell@system76.com
    tilingshell@ferrarodomenico.com
    gTile@vibou
)

# Ondara can't run alongside PaperWM, so install.sh stops while it is on.
PAPERWM_UUIDS=(paperwm@paperwm.github.com paperwm@hedning:matrix.org)

# The PaperWM extension that is on now, if any.
paperwm_enabled() {
    local enabled uuid
    enabled=$(gnome-extensions list --enabled 2>/dev/null || true)
    for uuid in "${PAPERWM_UUIDS[@]}"; do
        if grep -qxF "$uuid" <<< "$enabled"; then echo "$uuid"; return 0; fi
    done
    return 1
}

# The conflicting extensions that are on now, one per line.
conflicts_enabled() {
    local enabled uuid
    enabled=$(gnome-extensions list --enabled 2>/dev/null || true)
    for uuid in "${CONFLICTING[@]}"; do
        if grep -qxF "$uuid" <<< "$enabled"; then echo "$uuid"; fi
    done
}

disable_tilers() {
    local uuid status=0
    while IFS= read -r uuid; do
        [ -n "$uuid" ] || continue
        if gnome-extensions disable "$uuid"; then
            record ext "$uuid"
            echo "Disabled $uuid    (undo: gnome-extensions enable $uuid)"
        else
            echo "TODO: Could not turn off $uuid, which fights Ondara over windows: turn it off in the Extensions app."
            status=1
        fi
    done < <(conflicts_enabled)
    return $status
}

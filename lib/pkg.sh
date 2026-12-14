#!/usr/bin/env bash
# The package manager, and the record of what install.sh installed. Shared by
# install.sh and the installers in lib/components/.

# 1 when install.sh runs without sudo (--no-sudo, no sudo here, or no terminal
# to ask for the password): only what goes in your home folder is installed.
NO_SUDO=${NO_SUDO:-0}

PM=""
for candidate in apt-get dnf pacman zypper; do
    if command -v "$candidate" >/dev/null; then PM=$candidate; break; fi
done
unset candidate

# ---- Record of what install.sh installs ----
# uninstall.sh removes only the software listed here, so anything that was
# already on the machine stays. One tab-separated line per item:
#   pkg <package manager> <package>    snap <name>    file <path>
#   dir <path>        a folder in $HOME: an app from its release, a GNOME extension
#   repo <path>       a package source (or its signing key) install.sh added, outside $HOME
#   ext <uuid>        a conflicting extension this script disabled
#   enabled <uuid>    an extension this script enabled
#   alt <name> <auto or the path chosen before> <path>    an alternative this script pointed at <path>
MANIFEST="${XDG_STATE_HOME:-$HOME/.local/state}/ondara/installed"
# Settings install.sh and the extension change go, with what each held before,
# in originals.json and originals-shell.json next to it.

record() {
    local line
    line=$(printf '%s\t' "$@")
    line=${line%$'\t'}
    mkdir -p "$(dirname "$MANIFEST")"
    grep -qxF -- "$line" "$MANIFEST" 2>/dev/null || printf '%s\n' "$line" >> "$MANIFEST"
}

# The installed package that is, or provides, $1. Fedora's npm is nodejs-npm.
pkg_name() {
    case "$PM" in
        apt-get) [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = installed ] && echo "$1" ;;
        dnf|zypper) rpm -q --whatprovides "$1" --qf '%{NAME}\n' 2>/dev/null | head -n 1 ;;
        pacman) pacman -Qq "$1" 2>/dev/null | head -n 1 ;;
        *) return 1 ;;
    esac
}

# Print the packages among "$@" that aren't installed. Call it before an
# install, then hand its output to record_pkgs afterwards.
pkgs_missing() {
    local p
    for p in "$@"; do
        [ -n "$(pkg_name "$p" || true)" ] || echo "$p"
    done
}

record_pkgs() {
    local p name
    for p in "$@"; do
        name=$(pkg_name "$p" || true)
        if [ -n "$name" ]; then record pkg "$PM" "$name"; fi
    done
}

# Whether the package manager can install $1.
pkg_available() {
    case "$PM" in
        apt-get) apt-cache policy "$1" 2>/dev/null | grep 'Candidate:' | grep -qv '(none)' ;;
        dnf) dnf -q info "$1" >/dev/null 2>&1 ;;
        pacman) pacman -Si "$1" >/dev/null 2>&1 ;;
        zypper) zypper -q search -x "$1" >/dev/null 2>&1 ;;
        *) return 1 ;;
    esac
}

pkg_install() {
    case "$PM" in
        apt-get) sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" ;;
        dnf) sudo dnf install -y "$@" ;;
        pacman) sudo pacman -S --needed --noconfirm "$@" ;;
        zypper) sudo zypper --non-interactive install "$@" ;;
        *) echo "No supported package manager (apt-get, dnf, pacman or zypper)" >&2; return 1 ;;
    esac
}

# Refresh the package lists, after adding a package source.
pkg_refresh() {
    case "$PM" in
        apt-get) sudo apt-get update ;;
        dnf) sudo dnf makecache ;;
        zypper) sudo zypper --non-interactive --gpg-auto-import-keys refresh ;;
        pacman) sudo pacman -Sy ;;
    esac
}

# Install packages, recording the ones that weren't there before.
pkg_install_recorded() {
    local new status=0
    new=$(pkgs_missing "$@")
    pkg_install "$@" || status=$?
    # shellcheck disable=SC2086
    record_pkgs $new
    return $status
}

# Install a snap, recording it unless it was already there.
snap_install() {
    local had=false
    if snap list "$1" >/dev/null 2>&1; then had=true; fi
    sudo snap install "$@" || return 1
    if ! $had; then record snap "$1"; fi
}

# A package from the AUR, through paru or yay when present, otherwise makepkg.
# Records the package and the build tools it brought.
aur_install() {
    local pkg=$1 helper="" tmp status=1 new
    new=$(pkgs_missing "$pkg" git base-devel)
    command -v yay >/dev/null && helper=yay
    command -v paru >/dev/null && helper=paru
    if [ -n "$helper" ]; then
        "$helper" -S --needed --noconfirm "$pkg" && status=0
    else
        tmp=$(mktemp -d)
        sudo pacman -S --needed --noconfirm git base-devel &&
            git clone --depth 1 "https://aur.archlinux.org/$pkg.git" "$tmp/$pkg" &&
            (cd "$tmp/$pkg" && makepkg -si --needed --noconfirm) && status=0
        rm -rf "$tmp"
    fi
    # shellcheck disable=SC2086
    record_pkgs $new
    return $status
}

# Write a root-owned file (a package source), recording it when it is new.
# <path> <mode>, with the content on stdin.
put_repo_file() {
    local path=$1 mode=$2 had=false
    if sudo test -e "$path"; then had=true; fi
    sudo install -D -m "$mode" /dev/stdin "$path" || return 1
    if ! $had; then record repo "$path"; fi
}

# A command on PATH, or the snap of that name.
have_any() {
    local c
    for c in "$@"; do
        if command -v "$c" >/dev/null || [ -x "/snap/bin/$c" ]; then return 0; fi
    done
    return 1
}

download() {
    if command -v curl >/dev/null; then curl -fsSL -o "$2" "$1"
    elif command -v wget >/dev/null; then wget -qO "$2" "$1"
    else python3 -c 'import sys, urllib.request; urllib.request.urlretrieve(sys.argv[1], sys.argv[2])' "$1" "$2"
    fi
}

# ---- Apps from their own releases, into your home folder ----
# Without sudo, the apps that ship a build that runs anywhere come from that
# build: unpacked into ~/.local/opt/<name>, its commands linked into
# ~/.local/bin, both recorded so uninstall.sh removes them.

LOCAL_OPT="$HOME/.local/opt"
LOCAL_BIN="$HOME/.local/bin"

sha256_ok() {
    local sum=$1 file=$2 got
    if command -v sha256sum >/dev/null; then got=$(sha256sum "$file" | cut -d' ' -f1)
    else got=$(python3 -c 'import hashlib, sys; print(hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest())' "$file"); fi
    [ "$got" = "$sum" ] || { echo "The download's SHA-256 is $got, not $sum: left it out"; return 1; }
}

# The download URL and SHA-256 of a GitHub release's asset, as "<url> <sha256>".
#   github_asset <owner/repo> <asset name>
github_asset() {
    local json
    json=$(mktemp) || return 1
    download "https://api.github.com/repos/$1/releases/latest" "$json" || { rm -f "$json"; return 1; }
    python3 - "$json" "$2" <<'PY'
import json, sys
release = json.load(open(sys.argv[1]))
for asset in release.get("assets", []):
    if asset["name"] == sys.argv[2] and asset.get("digest", "").startswith("sha256:"):
        print(asset["browser_download_url"], asset["digest"].removeprefix("sha256:"))
        sys.exit(0)
sys.exit(f"No {sys.argv[2]} with a SHA-256 in the latest release")
PY
    local status=$?
    rm -f "$json"
    return $status
}

# Unpack a .tar.gz into <dest> after checking its SHA-256: the folder it holds
# (whatever its name, ./ or not), or all of it when it holds more. A copy
# already there is replaced only once the new one is unpacked.
#   unpack_release <dest> <url> <sha256>
unpack_release() {
    local dest=$1 url=$2 sum=$3 tmp stage top status=1
    tmp=$(mktemp -d) || return 1
    stage="$dest.new.$$"
    echo "Downloading $url"
    if download "$url" "$tmp/release.tar.gz" && sha256_ok "$sum" "$tmp/release.tar.gz" &&
        rm -rf "$stage" && mkdir -p "$stage/x" && tar -xzf "$tmp/release.tar.gz" -C "$stage/x"; then
        top=$(find "$stage/x" -mindepth 1 -maxdepth 1)
        if [ "$(printf '%s\n' "$top" | wc -l)" -eq 1 ] && [ -d "$top" ] && [ ! -L "$top" ]; then :; else top="$stage/x"; fi
        rm -rf "$dest" && mv "$top" "$dest" && status=0
    fi
    rm -rf "$tmp" "$stage"
    return $status
}

# An app from its release into ~/.local/opt/<name>, with its commands in ~/.local/bin.
#   local_install <name> <url> <sha256> <command>=<path inside the release>...
local_install() {
    local name=$1 url=$2 sum=$3 dest="$LOCAL_OPT/$1" pair link had=false
    shift 3
    [ -e "$dest" ] && had=true
    mkdir -p "$LOCAL_OPT" "$LOCAL_BIN" || return 1
    unpack_release "$dest" "$url" "$sum" || return 1
    $had || record dir "$dest"
    for pair in "$@"; do
        link="$LOCAL_BIN/${pair%%=*}"
        if [ -e "$link" ] && [ ! -L "$link" ]; then
            echo "TODO: $(short_path "$link") is a file of yours, so it doesn't run $name from ~/.local/opt/$name/${pair#*=}."
            continue
        fi
        [ -L "$link" ] || record file "$link"
        ln -sfn "$dest/${pair#*=}" "$link" || return 1
    done
    echo "Installed $name to $(short_path "$dest")"
}

# A desktop entry in ~/.local/share/applications, so the app is in the app grid.
#   local_desktop_entry <file name> <content>
local_desktop_entry() {
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
    mkdir -p "$dir" || return 1
    [ -e "$dir/$1" ] || record file "$dir/$1"
    printf '%s\n' "$2" > "$dir/$1"
    command -v update-desktop-database >/dev/null && update-desktop-database "$dir" 2>/dev/null || true
}

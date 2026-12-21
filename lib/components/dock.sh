#!/usr/bin/env bash
# A dock on the left that hides itself the way Ubuntu's does with "Auto-hide
# the Dock" on: it shows while the desktop has room for it and slides away
# when a window reaches it. Ubuntu Dock and Dash to Dock share the
# dash-to-dock schema. It is either system-wide (Ubuntu, the Debian and Fedora
# packages) or inside a Dash to Dock installed from extensions.gnome.org,
# which needs --schemadir.

DOCK_SCHEMA=org.gnome.shell.extensions.dash-to-dock
DOCK_UUID=dash-to-dock@micxgx.gmail.com
UBUNTU_DOCK_UUID=ubuntu-dock@ubuntu.com

dock_present() { extension_installed "$UBUNTU_DOCK_UUID" || extension_installed "$DOCK_UUID"; }

dock_pkg() {
    case "$PM" in
        apt-get) echo gnome-shell-extension-dashtodock ;;
        *) echo gnome-shell-extension-dash-to-dock ;;
    esac
}

# Run gsettings against the dock's schema, wherever it lives.
dock_gsettings() {
    local verb=$1 root dir
    shift
    if gsettings list-keys "$DOCK_SCHEMA" >/dev/null 2>&1; then
        gsettings "$verb" "$DOCK_SCHEMA" "$@"
        return
    fi
    for root in "${DATA_ROOTS[@]}"; do
        dir="$root/gnome-shell/extensions/$DOCK_UUID/schemas"
        if [ -f "$dir/gschemas.compiled" ]; then
            gsettings --schemadir "$dir" "$verb" "$DOCK_SCHEMA" "$@"
            return
        fi
    done
    return 1
}

# dock-fixed off is what Ubuntu's "Auto-hide the Dock" switch sets. The dock
# then dodges windows (intellihide) and comes back when the pointer pushes
# against the screen edge (autohide). ALL_WINDOWS: any window reaching the
# dock hides it, not just the focused app's. show-apps-at-top moves the
# "Show Apps" grid button from the bottom of the dock to the top.
# Each key's earlier value goes in ~/.local/state/ondara/originals.json, so
# uninstall.sh can put it back.
dock_set() {
    local path=/org/gnome/shell/extensions/dash-to-dock/$1 before=""
    if command -v dconf >/dev/null; then before=$(dconf read "$path" 2>/dev/null || true); fi
    dock_gsettings set "$1" "$2" || return 1
    if command -v dconf >/dev/null; then
        python3 app-themes/apply.py --remember-dconf "$path" "$before" || true
    fi
}

# Where Dash to Dock comes from: "pkg", the distribution's package, or "ego",
# extensions.gnome.org into your extensions folder, which needs no sudo (and
# GNOME keeps it updated from there).
dock_source() {
    if [ "$NO_SUDO" = 0 ] && [ -n "$PM" ] && pkg_available "$(dock_pkg)"; then echo pkg; else echo ego; fi
}

# Dash to Dock from extensions.gnome.org, the release for this GNOME Shell.
install_dock_ego() {
    local shell tmp url status=1
    shell=$(gnome-shell --version 2>/dev/null | sed -n 's/^GNOME Shell \([0-9]*\).*/\1/p')
    [ -n "$shell" ] || { echo "Can't tell which GNOME Shell this is"; return 1; }
    tmp=$(mktemp -d) || return 1
    if download "https://extensions.gnome.org/extension-info/?uuid=$DOCK_UUID&shell_version=$shell" "$tmp/info.json" &&
        url=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["download_url"])' "$tmp/info.json" 2>/dev/null) &&
        [[ "$url" == /[!/]* ]] &&   # a path on extensions.gnome.org, not another host
        echo "Downloading Dash to Dock for GNOME $shell from extensions.gnome.org" &&
        download "https://extensions.gnome.org$url" "$tmp/dock.zip" &&
        gnome-extensions install --force "$tmp/dock.zip"; then
        status=0
    else
        echo "extensions.gnome.org has no Dash to Dock for GNOME $shell"
    fi
    rm -rf "$tmp"
    [ $status -eq 0 ] && record dir "$EXT_ROOT/$DOCK_UUID"
    return $status
}

# Stock GNOME (Debian, Fedora) has no dock: install Dash to Dock and turn it
# on (Ubuntu's session turns Ubuntu Dock on by itself), then set it up.
dock_setup() {
    local new=false
    if ! dock_present; then
        if [ "${DOCK_SOURCE:-$(dock_source)}" = pkg ]; then
            pkg_install_recorded "$(dock_pkg)" || return 1
        else
            install_dock_ego || return 1
        fi
        extension_installed "$DOCK_UUID" || { echo "Dash to Dock is not where GNOME looks for it"; return 1; }
        new=true
    fi
    if ! extension_installed "$UBUNTU_DOCK_UUID" && enable_extension "$DOCK_UUID"; then
        record enabled "$DOCK_UUID"
        echo "Enabled Dash to Dock"
    fi
    dock_set dock-position LEFT &&
        dock_set dock-fixed false &&
        dock_set intellihide true &&
        dock_set intellihide-mode ALL_WINDOWS &&
        dock_set autohide true &&
        dock_set show-apps-at-top true || { echo "Could not change the dock's settings"; return 1; }
    echo "Put the dock on the left, hiding when windows need the room"
    # The hidden dock comes back when the pointer pushes against the screen
    # edge, and that push is measured from relative motion. A virtual machine's
    # pointer is an absolute tablet that stops at the edge without pushing, so
    # there the dock would never come back: show it when the pointer touches
    # the edge instead.
    if command -v systemd-detect-virt >/dev/null && systemd-detect-virt --vm --quiet &&
        [ "$(dock_gsettings get require-pressure-to-show 2>/dev/null)" = "true" ] &&
        dock_set require-pressure-to-show false 2>/dev/null; then
        echo "Made the dock show when the pointer touches the edge, as a virtual machine's pointer cannot push against it"
    fi
    if $new; then echo "The dock appears after you log out and back in."; fi
}

# ---- Ubuntu's Panel mode, off while installing ----
# Ubuntu's "Panel mode" switch (Settings > Ubuntu Desktop > Dock) is the
# dock's extend-height key: the dock stretches the full height of the screen
# and sits fixed against its edge. install.sh turns it off on Ubuntu before
# the first step and back on when it exits, however it exits.
PANEL_MODE_PAUSED=false
PANEL_MODE_USER_VALUE=""

panel_mode_pause() {
    [ -r /etc/os-release ] && [ "$(. /etc/os-release; printf '%s' "${ID:-}")" = ubuntu ] || return 0
    [ "$(dock_gsettings get extend-height 2>/dev/null)" = true ] || return 0
    # Empty when Panel mode is on only by Ubuntu's default; then putting it
    # back means resetting the key, not pinning it on.
    if command -v dconf >/dev/null; then
        PANEL_MODE_USER_VALUE=$(dconf read /org/gnome/shell/extensions/dash-to-dock/extend-height 2>/dev/null || true)
    else
        PANEL_MODE_USER_VALUE=true
    fi
    dock_gsettings set extend-height false 2>/dev/null || return 0
    PANEL_MODE_PAUSED=true
}

panel_mode_restore() {
    [ "$PANEL_MODE_PAUSED" = true ] || return 0
    PANEL_MODE_PAUSED=false
    if [ -n "$PANEL_MODE_USER_VALUE" ]; then
        dock_gsettings set extend-height true 2>/dev/null || true
    else
        dock_gsettings reset extend-height 2>/dev/null || true
    fi
}

#!/usr/bin/env bash
# Software from the distribution's packages (terminal apps, editors,
# browsers), Ghostty and Starship where they aren't packaged, the Nerd Font
# and the opt-in Ubuntu Sans font,
# Ghostty as the default terminal, and Ondara's themes and wallpapers.
# Each install_* or *_setup function is one installer step: it prints to the
# log and returns its own failures (see step in lib/tui.sh).

# Starship from its release goes in ~/.local/bin; let this run find it too.
export PATH="$HOME/.local/bin:$PATH"

# The distribution package for an item, when it has one. vim is vim-enhanced on Fedora.
distro_pkg() {
    case "$1" in
        vim) if [ "$PM" = dnf ]; then echo vim-enhanced; else echo vim; fi ;;
        btop|htop|git|neovim|starship|ghostty|chromium) echo "$1" ;;
        *) return 1 ;;
    esac
}

# Install the distribution packages, recording the new ones. The items whose
# package this system doesn't have go in PKG_FALLBACK, for their own steps.
PKG_FALLBACK=()
install_packages() {
    local key pkg pkgs=()
    PKG_FALLBACK=()
    for key in "$@"; do
        if pkg=$(distro_pkg "$key") && pkg_available "$pkg"; then pkgs+=("$pkg")
        else PKG_FALLBACK+=("$key"); fi
    done
    [ ${#pkgs[@]} -eq 0 ] || pkg_install_recorded "${pkgs[@]}"
}

# ---- Ghostty ----
# Debian and Ubuntu don't package Ghostty. ghostty.org points them at the
# community .deb builds from mkasberg/ghostty-ubuntu. The build for this
# release and architecture comes from the release pinned here, and is checked
# against its SHA-256 before apt installs it. Fedora doesn't package it
# either; ghostty.org points it at the scottames/ghostty COPR, added here as
# the same file "dnf copr enable" writes and recorded, so uninstall.sh removes
# it with Ghostty. Elsewhere, the Ghostty snap.
GHOSTTY_COPR_REPO="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:scottames:ghostty.repo"

ghostty_copr_repo() {
    local url=https://download.copr.fedorainfracloud.org/results/scottames/ghostty
    printf '[copr:copr.fedorainfracloud.org:scottames:ghostty]\nname=Copr repo for ghostty owned by scottames\nbaseurl=%s/fedora-$releasever-$basearch/\ntype=rpm-md\nskip_if_unavailable=True\ngpgcheck=1\ngpgkey=%s/pubkey.gpg\nrepo_gpgcheck=0\nenabled=1\nenabled_metadata=1\n' \
        "$url" "$url" | put_repo_file "$GHOSTTY_COPR_REPO" 644 || return 1
    pkg_refresh
}

GHOSTTY_DEB_URL=https://github.com/mkasberg/ghostty-ubuntu/releases/download

# The release the .deb builds are named for: an Ubuntu version (24.04) or a
# Debian codename (trixie), also for the distributions built on them.
ghostty_deb_release() (
    . /etc/os-release 2>/dev/null || exit 1
    case "${ID:-}" in
        debian) release=${VERSION_CODENAME:-} ;;
        ubuntu|pop|tuxedo|neon) release=${VERSION_ID:-} ;;
        linuxmint|zorin)
            case "${DEBIAN_CODENAME:-}:${UBUNTU_CODENAME:-}" in
                trixie:*) release=trixie ;;
                *:stonking) release=26.10 ;;
                *:resolute) release=26.04 ;;
                *:noble) release=24.04 ;;
                *) release="" ;;
            esac ;;
        *) release=${UBUNTU_VERSION_ID:-} ;;
    esac
    case "$release" in 24.04|26.04|26.10|trixie|forky) echo "$release" ;; *) exit 1 ;; esac
)

# The pinned build for <architecture>_<release>, as "<tag> <version> <sha256>".
# Ubuntu 24.04 stays on Ghostty 1.3.1, the last one built for it.
ghostty_deb_pin() {
    case "$1" in
        amd64_26.04) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 2d70bf419494362dffb6463d8ff3ab76c3fd1b0e247ea9b0b0aeda5c2fa4c681" ;;
        amd64_26.10) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 7c60f2124ddcae87f7f7d84cfb8e47c0229c7a636c589d00a4136d556f5fb3c9" ;;
        amd64_forky) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 9c6bc8ec8e18ffe599538d08e41e9e1eb8227bc2044ea0cb1dfb238a7f375450" ;;
        amd64_trixie) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 82cae2f554a6a666ac9a79095f32d1e9f100a000aa4ba5d45cfea22e1e16c2b6" ;;
        arm64_26.04) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 17c15d4ab6b0d46a84d333609038d1aca59d60a6196027e165f8f66764979922" ;;
        arm64_26.10) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 e9465d6b11f17a0e3e5251c0ce77a146a6b69c69a4488db902d1c6b1e7d4a555" ;;
        arm64_forky) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 d8ab1de68dd75f90d71c65758683d3f504737050979acffe5b36f058c3e726f1" ;;
        arm64_trixie) echo "1.4.0-0-ppa2 1.4.0-0.ppa2 ceaf126fb1714427e910dddb2a5bc4062128415092da7b0a50cd7610d04e8ec3" ;;
        amd64_24.04) echo "1.3.1-0-ppa2 1.3.1-0.ppa2 478d440153ef544426418efc7d6d8901715359f452c46be29071901a94b8cd47" ;;
        arm64_24.04) echo "1.3.1-0-ppa2 1.3.1-0.ppa2 91063815b6ce3d834d59714b4ad0310f744448b6716836d035b3d331d1923363" ;;
        *) return 1 ;;
    esac
}

install_ghostty_deb() {
    local arch release tag version sum file tmp status=1
    arch=$(dpkg --print-architecture) && release=$(ghostty_deb_release) &&
        read -r tag version sum < <(ghostty_deb_pin "${arch}_$release") && [ -n "$sum" ] ||
        { echo "No pinned Ghostty .deb for this system"; return 1; }
    file="ghostty_${version}_${arch}_$release.deb"
    tmp=$(mktemp -d) || return 1
    chmod 755 "$tmp"   # apt reads local .debs as its unprivileged _apt user
    echo "Downloading $GHOSTTY_DEB_URL/$tag/$file"
    download "$GHOSTTY_DEB_URL/$tag/$file" "$tmp/$file" && sha256_ok "$sum" "$tmp/$file" &&
        pkg_install "$tmp/$file" && status=0
    rm -rf "$tmp"
    return $status
}

install_ghostty() {
    local new
    new=$(pkgs_missing ghostty)
    if [ "$PM" = apt-get ] && install_ghostty_deb; then
        # shellcheck disable=SC2086
        record_pkgs $new
    elif [ "$PM" = dnf ]; then
        if ! pkg_available ghostty; then ghostty_copr_repo || return 1; fi
        pkg_install_recorded ghostty
    elif command -v snap >/dev/null; then
        snap_install ghostty --classic
    else
        echo "TODO: Install Ghostty, the terminal Super+Enter opens: https://ghostty.org/docs/install/binary"
        return 1
    fi
}

# ---- btop and Neovim from their releases, without sudo ----
# Static builds from the GitHub releases pinned here, each checked against its
# SHA-256, into ~/.local/opt with the command in ~/.local/bin (local_install
# in lib/pkg.sh).
BTOP_VERSION=1.4.8
NVIM_VERSION=0.13.0

# This machine's build, as "<file> <sha256>".
btop_asset() {
    case "$(uname -m)" in
        x86_64) echo "btop-x86_64-unknown-linux-musl.tar.gz af589cf82cc9ea9c29ce050b9239a13bef2d1492256d476156e1054a42ce89ad" ;;
        aarch64) echo "btop-aarch64-unknown-linux-musl.tar.gz 95328e26ab08f42033af26628e2d169206a5a420f35669ce17459ef85114c14c" ;;
        *) return 1 ;;
    esac
}

nvim_asset() {
    case "$(uname -m)" in
        x86_64) echo "nvim-linux-x86_64.tar.gz c5729f72f4e1928b5a986237f6b9e0751471724734389c3d6110dab857a805a0" ;;
        aarch64) echo "nvim-linux-arm64.tar.gz 2b7008f7f7dbf794b5d9e9a21422d629b4e46df98954b67eca1e0700c21f98b8" ;;
        *) return 1 ;;
    esac
}

install_btop_local() {
    local asset sum
    read -r asset sum < <(btop_asset) && [ -n "$sum" ] || { echo "btop has no build for $(uname -m)"; return 1; }
    local_install btop "https://github.com/aristocratos/btop/releases/download/v$BTOP_VERSION/$asset" "$sum" btop=bin/btop || return 1
    local_desktop_entry btop.desktop "$(sed -e "s|^Exec=.*|Exec=$LOCAL_BIN/btop|" -e "s|^Icon=.*|Icon=$LOCAL_OPT/btop/Img/icon.svg|" "$LOCAL_OPT/btop/btop.desktop")"
}

install_neovim_local() {
    local asset sum
    read -r asset sum < <(nvim_asset) && [ -n "$sum" ] || { echo "Neovim has no build for $(uname -m)"; return 1; }
    local_install neovim "https://github.com/neovim/neovim/releases/download/v$NVIM_VERSION/$asset" "$sum" nvim=bin/nvim
}

# ---- Starship, from its release into ~/.local/bin ----
# The static build from the GitHub release pinned here, checked against its SHA-256.
STARSHIP_VERSION=1.28.1

# This machine's build, as "<target> <sha256>".
starship_asset() {
    case "$(uname -m)" in
        x86_64) echo "x86_64-unknown-linux-musl e37c84a07c3ed34da273934c2474380ddac1f1c67a6593051e8a938b04e3e168" ;;
        aarch64) echo "aarch64-unknown-linux-musl d75976c3c9dc52da148657e7615ac04f7aa93ae0c87e5c67cd938e252812bdb4" ;;
        armv7l) echo "arm-unknown-linux-musleabihf 560a789306e9c4bd8846755c0e4f6a01b0aecfcf55026b1ccd17da1bdc30d5b1" ;;
        *) return 1 ;;
    esac
}

install_starship() {
    local target sum url tmp had=false status=1 bin="$HOME/.local/bin/starship"
    read -r target sum < <(starship_asset) && [ -n "$sum" ] ||
        { echo "TODO: Starship has no pinned build for $(uname -m): install it from https://starship.rs"; return 1; }
    [ -e "$bin" ] && had=true
    url="https://github.com/starship/starship/releases/download/v$STARSHIP_VERSION/starship-$target.tar.gz"
    tmp=$(mktemp -d) || return 1
    echo "Downloading $url"
    download "$url" "$tmp/starship.tar.gz" && sha256_ok "$sum" "$tmp/starship.tar.gz" &&
        tar -xzf "$tmp/starship.tar.gz" -C "$tmp" starship && mkdir -p "$HOME/.local/bin" &&
        install -m 755 "$tmp/starship" "$bin" && status=0
    rm -rf "$tmp"
    if [ $status -eq 0 ] && ! $had; then record file "$bin"; fi
    return $status
}

# ---- JetBrainsMono Nerd Font ----
# Ghostty's font (12pt, set in its config), the top bar's and the Super
# menu's font, and the icons in Starship's prompt. Goes in ~/.local/share/fonts.
NERDFONT_URL=https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/JetBrainsMono.tar.xz
NERDFONT_SHA256=04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf
NERDFONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/ondara-jetbrainsmono-nerd"

# fc-list matches the family itself: piping its output into grep -q would
# fail under pipefail, as fc-list dies of SIGPIPE when grep stops reading early.
font_present() { [[ -n "$(fc-list 'JetBrainsMono Nerd Font' family 2>/dev/null)" ]]; }

install_font() {
    python3 - "$NERDFONT_URL" "$NERDFONT_SHA256" "$NERDFONT_DIR" <<'PY' || return 1
import hashlib, io, os, sys, tarfile, urllib.request
url, sha, dest = sys.argv[1:]
data = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "ondara-install"}), timeout=120).read()
if hashlib.sha256(data).hexdigest() != sha:
    sys.exit("JetBrainsMono Nerd Font: checksum mismatch")
os.makedirs(dest, exist_ok=True)
with tarfile.open(fileobj=io.BytesIO(data), mode="r:xz") as archive:
    for member in archive.getmembers():
        name = os.path.basename(member.name)
        if member.isfile() and name.endswith((".ttf", ".txt", ".md")) and not name.startswith("."):
            with open(os.path.join(dest, name), "wb") as out:
                out.write(archive.extractfile(member).read())
PY
    fc-cache -f "$NERDFONT_DIR" >/dev/null 2>&1 || true
    echo "Installed JetBrainsMono Nerd Font to $NERDFONT_DIR"
}

# ---- Ubuntu Sans font (opt-in) ----
# Canonical's Ubuntu Sans, the font Ubuntu itself uses, for GNOME's interface,
# document and window-title fonts. The places that use the Nerd Font (Ghostty,
# the top bar, the Super menu) and GNOME's monospace font keep theirs. Debian
# packages it only in non-free, so it comes from Canonical's GitHub release,
# into ~/.local/share/fonts like the Nerd Font.
UBUNTUFONT_URL=https://github.com/canonical/Ubuntu-Sans-fonts/releases/download/v1.006/UbuntuSans-fonts-1.006.zip
UBUNTUFONT_SHA256=20aa7af47beaa6d64327782f7bf60df375edeedbdee2fe407e0bf9721890fb83
UBUNTUFONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/ondara-ubuntu-sans"

ubuntu_font_installed() { [[ -n "$(fc-list 'Ubuntu Sans' family 2>/dev/null)" ]]; }

# Installed, and GNOME's fonts set to it already.
ubuntu_font_present() {
    ubuntu_font_installed || return 1
    [[ "$(gsettings get org.gnome.desktop.interface font-name 2>/dev/null)" == "'Ubuntu Sans "* ]] &&
        [[ "$(gsettings get org.gnome.desktop.interface document-font-name 2>/dev/null)" == "'Ubuntu Sans "* ]] &&
        [[ "$(gsettings get org.gnome.desktop.wm.preferences titlebar-font 2>/dev/null)" == "'Ubuntu Sans "* ]]
}

install_ubuntu_font() {
    python3 - "$UBUNTUFONT_URL" "$UBUNTUFONT_SHA256" "$UBUNTUFONT_DIR" <<'PY' || return 1
import hashlib, io, os, sys, urllib.request, zipfile
url, sha, dest = sys.argv[1:]
data = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "ondara-install"}), timeout=120).read()
if hashlib.sha256(data).hexdigest() != sha:
    sys.exit("Ubuntu Sans: checksum mismatch")
os.makedirs(dest, exist_ok=True)
# The two variable fonts (upright and italic) carry every weight and width.
with zipfile.ZipFile(io.BytesIO(data)) as archive:
    for member in archive.namelist():
        parts = member.split("/")
        name = parts[-1]
        if "__MACOSX" in parts or name.startswith("."):
            continue
        if (len(parts) > 1 and parts[-2] == "variable" and name.endswith(".ttf")) or name == "LICENCE.txt":
            with open(os.path.join(dest, name), "wb") as out:
                out.write(archive.read(member))
PY
    fc-cache -f "$UBUNTUFONT_DIR" >/dev/null 2>&1 || true
    echo "Installed Ubuntu Sans to $UBUNTUFONT_DIR"
}

# The font, if it isn't here, then GNOME's interface, document and titlebar
# fonts set to it (recorded, so uninstall.sh puts back what you had).
ubuntu_font_setup() {
    if ! ubuntu_font_installed; then install_ubuntu_font || return 1; fi
    ubuntu_font_installed || { echo "Ubuntu Sans is still missing after installing it"; return 1; }
    python3 app-themes/apply.py --defaults ubuntu-font
}

# ---- Default terminal and browser, system-wide ----
# On Debian and Ubuntu the x-terminal-emulator command is the default terminal
# and x-www-browser (gnome-www-browser for GNOME) the default browser. Ghostty's
# and Chromium's packages register themselves as choices for them. Pick them,
# once: the record keeps what was chosen before for uninstall.sh, and a later
# change of yours (sudo update-alternatives --config x-terminal-emulator) stays.
#   prefer_alternative <name> <pattern its path matches> <what it becomes>
prefer_alternative() {
    local name=$1 pattern=$2 label=$3 query path before mode
    command -v update-alternatives >/dev/null || return 0
    if [ "$NO_SUDO" != 0 ]; then
        echo "Left the system-wide $name as it is (no sudo); your own default is set"
        return 0
    fi
    if grep -q $'^alt\t'"$name"$'\t' "$MANIFEST" 2>/dev/null; then return 0; fi
    query=$(LC_ALL=C update-alternatives --query "$name" 2>/dev/null || true)
    path=$(awk -v pattern="$pattern" '$1 == "Alternative:" && $2 ~ pattern {print $2; exit}' <<< "$query")
    before=$(awk '$1 == "Value:" {print $2; exit}' <<< "$query")
    if grep -q '^Status: auto' <<< "$query"; then mode=auto; else mode=$before; fi
    if [ -n "$path" ] && [ "$before" != "$path" ]; then
        if sudo update-alternatives --set "$name" "$path" >/dev/null; then
            record alt "$name" "$mode" "$path"
            echo "Made $label ($name)"
        else
            echo "Could not make $path the system's $name"
            return 1
        fi
    fi
}

# Ghostty needs OpenGL 4.3. Some GPUs, such as the virtual ones in VMware and
# VirtualBox (vmwgfx, OpenGL 4.1), can't create that context, so Ghostty quits
# at launch with "failed to create EGL context err=error.BadMatch". There,
# Mesa's software renderer (llvmpipe) runs it instead. GNOME starts Ghostty by
# D-Bus activation, which goes through its systemd user service, so the
# variable goes in a drop-in for that; a copy of its desktop entry sets it too,
# for launchers that run Exec= directly. Both carry GHOSTTY_GL_MARK, so a later
# run (once the GPU can do 4.3) and uninstall.sh delete only Ondara's copies.
GHOSTTY_GL_MARK="Ondara: Ghostty needs OpenGL 4.3, which this GPU lacks"
GHOSTTY_GL_DROPIN="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/app-com.mitchellh.ghostty.service.d/ondara-software-gl.conf"
GHOSTTY_GL_DESKTOP="${XDG_DATA_HOME:-$HOME/.local/share}/applications/com.mitchellh.ghostty.desktop"

# Whether this GPU can create the OpenGL 4.3 core context Ghostty asks for:
# 0 it can, 1 it can't, 2 couldn't tell (no libEGL, no GPU device).
gl43_status() {
    env -u LIBGL_ALWAYS_SOFTWARE -u GALLIUM_DRIVER python3 - <<'PY'
import ctypes, ctypes.util, sys
name = ctypes.util.find_library("EGL")
if not name:
    sys.exit(2)
egl = ctypes.CDLL(name)
egl.eglGetProcAddress.restype = ctypes.c_void_p
egl.eglGetProcAddress.argtypes = [ctypes.c_char_p]
egl.eglGetDisplay.restype = ctypes.c_void_p
egl.eglGetDisplay.argtypes = [ctypes.c_void_p]
egl.eglInitialize.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
egl.eglCreateContext.restype = ctypes.c_void_p
egl.eglCreateContext.argtypes = [ctypes.c_void_p] * 3 + [ctypes.POINTER(ctypes.c_int)]
egl.eglDestroyContext.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
egl.eglTerminate.argtypes = [ctypes.c_void_p]
# Mesa's surfaceless platform: the GPU's render node, without a session.
display = None
address = egl.eglGetProcAddress(b"eglGetPlatformDisplayEXT")
if address:
    get_platform = ctypes.CFUNCTYPE(ctypes.c_void_p, ctypes.c_uint, ctypes.c_void_p, ctypes.c_void_p)(address)
    display = get_platform(0x31DD, None, None)  # EGL_PLATFORM_SURFACELESS_MESA
display = display or egl.eglGetDisplay(None)
if not display or not egl.eglInitialize(display, None, None):
    sys.exit(2)
if not egl.eglBindAPI(0x30A2):  # EGL_OPENGL_API
    sys.exit(2)
# Major 4, minor 3, core profile, as Ghostty asks for (EGL_NO_CONFIG_KHR).
attributes = (ctypes.c_int * 7)(0x3098, 4, 0x30FB, 3, 0x30FD, 1, 0x3038)
context = egl.eglCreateContext(display, None, None, attributes)
if context:
    egl.eglDestroyContext(display, context)
egl.eglTerminate(display)
sys.exit(0 if context else 1)
PY
}

ghostty_gl_marked() {
    grep -qF "$GHOSTTY_GL_MARK" "$1" 2>/dev/null
}

ghostty_software_gl() {
    local status=0 source dir file dropin
    gl43_status || status=$?
    if [ "$status" -eq 2 ]; then
        echo "Could not check this GPU's OpenGL version; Ghostty is left as it is"
        return 0
    fi
    if [ "$status" -eq 0 ]; then
        # The GPU can do it now: take back a fallback an earlier run set up.
        local removed=false
        for file in "$GHOSTTY_GL_DROPIN" "$GHOSTTY_GL_DESKTOP"; do
            if ghostty_gl_marked "$file"; then rm -f "$file" && removed=true; fi
        done
        rmdir "$(dirname "$GHOSTTY_GL_DROPIN")" 2>/dev/null || true
        if $removed; then
            systemctl --user daemon-reload 2>/dev/null || true
            echo "This GPU has OpenGL 4.3 now, so Ghostty uses it again instead of software rendering"
        fi
        return 0
    fi

    dropin=$(printf '# %s\n# (see ghostty_software_gl in lib/components/apps.sh).\n[Service]\nEnvironment=LIBGL_ALWAYS_SOFTWARE=1' "$GHOSTTY_GL_MARK")
    if [ "$(cat "$GHOSTTY_GL_DROPIN" 2>/dev/null)" != "$dropin" ]; then
        mkdir -p "$(dirname "$GHOSTTY_GL_DROPIN")" || return 1
        printf '%s\n' "$dropin" > "$GHOSTTY_GL_DROPIN" || return 1
        systemctl --user daemon-reload 2>/dev/null || true
        # A Ghostty service already running started without the variable, so it
        # has no windows that work: restart it to pick the variable up. Only
        # here, so a rerun never closes the terminal running install.sh.
        systemctl --user try-restart app-com.mitchellh.ghostty.service 2>/dev/null || true
    fi

    # The desktop entry, unless the user has their own copy.
    if [ -e "$GHOSTTY_GL_DESKTOP" ] && ! ghostty_gl_marked "$GHOSTTY_GL_DESKTOP"; then
        echo "Left your own $GHOSTTY_GL_DESKTOP as it is"
    else
        for dir in /usr/local/share/applications /usr/share/applications; do
            source="$dir/com.mitchellh.ghostty.desktop"
            [ -f "$source" ] || continue
            mkdir -p "$(dirname "$GHOSTTY_GL_DESKTOP")" || return 1
            { echo "# $GHOSTTY_GL_MARK"
              sed 's/^Exec=ghostty /Exec=env LIBGL_ALWAYS_SOFTWARE=1 ghostty /' "$source"
            } > "$GHOSTTY_GL_DESKTOP" || return 1
            break
        done
    fi
    echo "This GPU can't give Ghostty OpenGL 4.3, so Ghostty renders in software (LIBGL_ALWAYS_SOFTWARE=1)"
}

# Ghostty's Nerd Font at 12pt, its blur and transparency, no title bar and 12px
# of padding (each unless its config sets its own), software rendering where the GPU lacks OpenGL 4.3, Ghostty as
# the default terminal (xdg-terminals.list, GNOME's setting and
# x-terminal-emulator), and pinned to the dock.
ghostty_setup() {
    have_any ghostty || { echo "Ghostty is not installed"; return 1; }
    python3 app-themes/apply.py --defaults ghostty || return 1
    ghostty_software_gl || return 1
    prefer_alternative x-terminal-emulator '/ghostty$' "Ghostty the default terminal"
}

# ---- Themes and wallpapers ----

# Copy the themes' wallpapers (themes/, ondara-themes) into
# ~/.local/share/ondara/backgrounds/<theme>/.
# Files already there are left alone, so images the user added or replaced stay.
# A renamed theme's folder moves to its new name first (RENAMED_THEMES in
# src/core/menu/palette.ts), so images the user added there come along.
BG_DEST="${XDG_DATA_HOME:-$HOME/.local/share}/ondara/backgrounds"
copy_wallpapers() {
    local src rel old new added=0 pair pfx
    [ -d themes/themes ] || return 0
    for pair in \
        mr-robot:night-shift solaris:solaris-dark glacier:sora tmac2k:neon \
        catppuccin:lavender-dusk catppuccin-latte:lavender-dawn everforest:mossbank \
        everforest-light:mossbank-light flexoki-light:parchment gruvbox:ember \
        gruvbox-light:ember-light hackerman:mainframe kanagawa:ukiyo kanagawa-lotus:ukiyo-day \
        nord:fjord rose-pine:petal tokyo-night:shibuya tokyo-night-day:shibuya-day white:chalk; do
        old=${pair%%:*} new=${pair#*:}
        if [ -d "$BG_DEST/$old" ] && [ ! -e "$BG_DEST/$new" ]; then
            mv "$BG_DEST/$old" "$BG_DEST/$new" || return 1
        fi
        # Wallpapers named for the theme (nord-01-geometric.jpg, and
        # 0-0_nord-06-... as the starting one) take the new name too.
        for pfx in "" 0-0_; do
            for src in "$BG_DEST/$new/$pfx$old"-[0-9][0-9]-*; do
                [ -f "$src" ] || continue
                rel=${src##*/$pfx$old-}
                [ -e "$BG_DEST/$new/$pfx$new-$rel" ] || mv "$src" "$BG_DEST/$new/$pfx$new-$rel" || return 1
            done
        done
    done
    # The wallpaper each theme starts on is named 0-0_<name> (ondara-themes
    # 0.5.0), so it sorts first everywhere. The copy installed under its old
    # name takes the new one, rather than showing up twice.
    while IFS= read -r -d '' src; do
        rel=${src#themes/themes/}
        new="$BG_DEST/${rel%%/*}/${src##*/}"
        old="${new%/*}/${src##*/0-0_}"
        if [ -f "$old" ] && [ ! -e "$new" ]; then
            mv "$old" "$new" || return 1
        fi
    done < <(find themes/themes -path '*/backgrounds/0-0_*' -type f -print0)
    # themes/themes/<theme>/backgrounds/<image> goes to $BG_DEST/<theme>/<image>.
    while IFS= read -r -d '' src; do
        rel=${src#themes/themes/}
        rel=${rel%%/*}/${src##*/}
        [ -e "$BG_DEST/$rel" ] && continue
        mkdir -p "$BG_DEST/$(dirname "$rel")" || return 1
        cp "$src" "$BG_DEST/$rel" && added=$((added + 1))
    done < <(find themes/themes -path '*/backgrounds/*' -type f ! -name '.*' -print0)
    echo "Added $added theme wallpapers to $BG_DEST"
}

# The theme picked in the Super menu, or nothing.
current_theme() {
    local theme
    [ -f "$DEST/schemas/gschemas.compiled" ] || return 1
    theme=$(gsettings --schemadir "$DEST/schemas" get org.gnome.shell.extensions.ondara theme 2>/dev/null) || return 1
    theme=${theme#\'}; theme=${theme%\'}
    [ -n "$theme" ] && echo "$theme"
}

# Wallpapers; btop's transparent background, GNOME Terminal's font and
# transparency to match Ghostty, GNOME's own fonts back; and the theme you
# picked applied to every app installed now (the extension does that itself
# for an imported Omarchy theme, at next login).
themes_setup() {
    local theme
    copy_wallpapers || return 1
    python3 app-themes/apply.py --defaults apps || return 1
    if theme=$(current_theme) && [ -f "$DEST/app-themes/$theme/label" ]; then
        echo "Applying the $theme theme to the apps installed now"
        python3 "$DEST/app-themes/apply.py" "$theme" || return 1
    fi
}

# Square corners for GTK and libadwaita windows, in a marked block in
# ~/.config/gtk-4.0/gtk.css and gtk-3.0/gtk.css, so they meet the focus border.
corners_present() {
    local config="${XDG_CONFIG_HOME:-$HOME/.config}"
    grep -qF '/* >>> ondara' "$config/gtk-4.0/gtk.css" 2>/dev/null &&
        grep -qF '/* >>> ondara' "$config/gtk-3.0/gtk.css" 2>/dev/null
}

corners_setup() {
    python3 app-themes/apply.py --defaults corners
}

# Starship's prompt turned on in ~/.bashrc, in the Ondara theme's colors.
starship_setup() {
    command -v starship >/dev/null || { echo "Starship is not installed"; return 1; }
    python3 app-themes/apply.py --defaults starship
}

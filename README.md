<h1 align="center">Ondara</h1>

<p align="center">
  <b>Scrollable tiling for GNOME, and 34 themes that restyle the whole desktop in one keystroke.</b>
</p>

<p align="center">
  <img src="docs/images/hero.jpg" alt="Ondara on GNOME with the Neon theme: Files and Neovim in Ghostty tiled side by side as columns" width="100%">
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#the-super-menu">Super menu</a> ·
  <a href="#34-themes">Themes</a> ·
  <a href="#keys">Keys</a> ·
  <a href="docs/SPEC.md">Spec</a>
</p>

Ondara turns every GNOME workspace into an endless horizontal strip of
columns. New windows open beside the one you're on instead of piling on top
of it, a column can hold several stacked windows, and the keyboard drives
everything. It works the way [niri](https://github.com/YaLTeR/niri) does, but
inside the stock GNOME you already run (46–50, Wayland first): your apps,
settings, extensions and login screen all stay as they are.

## Why Ondara

- **Tiling without leaving GNOME.** It's an extension, not a new compositor.
  Switch back to normal floating windows from the menu at any time, with no
  logout, and your columns are still there when you switch back.
- **Windows never get squeezed.** Columns keep the width you gave them, and
  the strip scrolls to the one you focus. Cycle 1/3, 1/2, 2/3 and full width
  with Super+R.
- **Keyboard first.** Focus, move, resize, tuck windows into columns and pull
  them out again, all from the keyboard. Every key can be rebound.
- **One menu for everything.** Super+Space opens a launcher for apps, themes,
  wallpapers, window modes, keybinds and power.
- **One theme, the whole desktop.** A theme sets the menu, focus border, top
  bar, GNOME's accent and light or dark style, the wallpaper, the folder colors
  in Files, and Ghostty, btop, Vim, Neovim and VS Code.
- **Omarchy themes too.** Import [Omarchy](https://omarchy.org)'s official and
  community themes, wallpapers included, in a couple of keystrokes.

## The Super menu

Press **Super+Space** and type to search, or walk the categories with the
arrow keys. Highlight a theme to preview its colors right in the menu, press
Enter to apply it everywhere.

<table>
  <tr>
    <td width="50%"><img src="docs/images/menu-themes.jpg" alt="The Super menu's Themes page"></td>
    <td width="50%"><img src="docs/images/menu-keybinds.jpg" alt="The Super menu's Keybinds page, a key reference"></td>
  </tr>
  <tr>
    <td align="center">Appearance › Themes</td>
    <td align="center">Keybinds, a cheat sheet one keystroke away</td>
  </tr>
</table>

## 34 themes

Every theme comes with its own wallpapers and colors for the apps you use
most. A few of them:

<table>
  <tr>
    <td width="33%" align="center"><img src="docs/images/theme-shibuya.jpg" alt="The Shibuya theme with the Super menu open"><br>Shibuya</td>
    <td width="33%" align="center"><img src="docs/images/theme-lavender-dawn.jpg" alt="The Lavender Dawn theme with the Super menu open"><br>Lavender Dawn</td>
    <td width="33%" align="center"><img src="docs/images/theme-dracula.jpg" alt="The Dracula theme with the Super menu open"><br>Dracula</td>
  </tr>
  <tr>
    <td width="33%" align="center"><img src="docs/images/theme-ember.jpg" alt="The Ember theme with the Super menu open"><br>Ember</td>
    <td width="33%" align="center"><img src="docs/images/theme-ukiyo.jpg" alt="The Ukiyo theme with the Super menu open"><br>Ukiyo</td>
    <td width="33%" align="center"><img src="docs/images/theme-mossbank-light.jpg" alt="The Mossbank Light theme with the Super menu open"><br>Mossbank Light</td>
  </tr>
  <tr>
    <td width="33%" align="center"><img src="docs/images/theme-nightfox.jpg" alt="The Nightfox theme with the Super menu open"><br>Nightfox</td>
    <td width="33%" align="center"><img src="docs/images/theme-petal.jpg" alt="The Petal theme with the Super menu open"><br>Petal</td>
    <td width="33%" align="center"><img src="docs/images/theme-fjord.jpg" alt="The Fjord theme with the Super menu open"><br>Fjord</td>
  </tr>
  <tr>
    <td width="33%" align="center"><img src="docs/images/theme-solarized-dark.jpg" alt="The Solarized Dark theme with the Super menu open"><br>Solarized Dark</td>
    <td width="33%" align="center"><img src="docs/images/theme-monokai-pro.jpg" alt="The Monokai Pro theme with the Super menu open"><br>Monokai Pro</td>
    <td width="33%" align="center"><img src="docs/images/theme-mainframe.jpg" alt="The Mainframe theme with the Super menu open"><br>Mainframe</td>
  </tr>
  <tr>
    <td width="33%" align="center"><img src="docs/images/theme-night-shift.jpg" alt="The Night Shift theme with the Super menu open"><br>Night Shift</td>
    <td width="33%" align="center"><img src="docs/images/theme-neon.jpg" alt="The Neon theme with the Super menu open"><br>Neon</td>
    <td width="33%" align="center"><img src="docs/images/theme-github-dark.jpg" alt="The GitHub Dark theme with the Super menu open"><br>GitHub Dark</td>
  </tr>
</table>

Several are built on well-known palettes and go by names of their own:
Shibuya is Ondara's take on Tokyo Night, Fjord on Nord, Ember on Gruvbox,
Lavender Dusk and Lavender Dawn on Catppuccin, and so on (the full list is in
[ondara-themes](https://github.com/tmac2k/ondara-themes#themes)). If you used
one under its old name, Ondara switches you to the new one and keeps your
wallpapers.

The themes come from [ondara-themes](https://github.com/tmac2k/ondara-themes),
shared with Ondara for macOS. More on how theming works under
[Themes](#themes).

## Install

```sh
git clone --recurse-submodules https://github.com/tmac2k/ondara-gnome.git
cd ondara-gnome
./install.sh
```

The installer asks what to set up and changes nothing until you confirm.
`./uninstall.sh` removes exactly what it installed. See [Building](#building)
for every option.

## Keys

| Keys | Action |
|---|---|
| Super+Left / Right | Focus the previous / next column |
| Super+Up / Down | Focus the tile above / below |
| Super+Shift+Left / Right | Move the window left / right, tucking it into neighbors and expelling it out of them |
| Super+Shift+Up / Down | Move the window up / down inside its column |
| Super+Plus / Minus | Make the column wider / narrower |
| Ctrl+Super+Plus / Minus | Make the tile taller / shorter |
| Ctrl+Super+Left / Right | Switch workspace (GNOME's own switcher) |
| Ctrl+Shift+Super+Left / Right | Move the window to the previous / next workspace |
| Super+1 … 9 | Switch to workspace N |
| Super+Shift+1 … 9 | Move the window to workspace N (and follow it) |
| Super+R | Cycle width presets (1/3, 1/2, 2/3, full) |
| Super+F | Toggle "maximize column" |
| Super+Shift+F | Toggle fullscreen |
| Super+C | Center the column |
| Super+T | Toggle floating |
| Super+0 | Reset column width and tile heights |
| Super+Home / End | Focus the first / last column |
| Super+Period / Comma | Focus the monitor on the right / left |
| Super+Shift+Alt+Left / Right | Move the window to the monitor on the left / right |
| Super+Enter | Open a new Ghostty window |
| Super+Shift+Enter | Open the default web browser |
| Super+E | Open the home folder in the default file manager |
| Super+W | Close the active window |

You can rebind every key in the preferences window.

## Window modes

Open the Super menu with **Super+Space** and choose **Windows**:

- **Scrolling** (the default) tiles windows in columns on a scrolling strip.
- **Floating** gives every window back to GNOME as a normal floating window.
  Super+Space, Super+Enter, Super+Shift+Enter, Super+E and Super+W stay bound. GNOME's own
  Super+arrow keys and edge tiling come back.

Ghostty windows get their title bar back in Floating and lose it in Scrolling,
open ones included. Ondara switches `window-decoration` in your Ghostty config
between `auto` and `none`; if you set it to `client` or `server`, it stays.

The switch happens right away, with no need to log out. When you switch back
to Scrolling, your previous column layout comes back.

## Themes

Open the Super menu with **Super+Space** and choose **Appearance → Themes**.
The themes, their wallpapers and the app templates come from
[ondara-themes](https://github.com/tmac2k/ondara-themes), shared with Ondara
for macOS; Neon is the default.
Highlight a theme with the arrow keys or pointer to preview its colors in the
menu. Press Enter or click to apply it to the menu, focus border, workspace
numbers, and supported apps.

Ondara sets the colors for btop, Ghostty, Vim, Neovim, and VS Code. htop uses
the selected terminal palette in Ghostty, the default GNOME Terminal or
Ptyxis profile, and VS Code's integrated terminal. VS Code uses its
`code` command to install a bundled color-theme extension. Vim picks up
the colors on its next launch or with `:colorscheme ondara`. btop draws
no background of its own, so the terminal's transparency shows through;
the installer sets this too, before you pick a theme.

GNOME Terminal's default profile also gets Ghostty's font face, font size and
transparency (JetBrainsMono Nerd Font 12 at 75% opacity unless your Ghostty
config says otherwise). Ondara sets each of these only while it is unset or still holds the
value Ondara last wrote, so changes you make in GNOME Terminal's preferences stay.

Picking a theme also sets GNOME's accent color, light or dark style, and
wallpaper, and colors the folder icons in Files with the theme's exact accent.
The folders come from a small icon theme Ondara writes to
`~/.local/share/icons/Ondara-Folders-<color>/` on top of Adwaita; if you use a
different icon theme, Ondara leaves it alone.

Each theme remembers its own background. **Appearance › Backgrounds** in the
Super menu shows the current theme's wallpapers as large previews across the
monitor, with the theme's solid color as the last one. Go through them with ←/→
(Page Up/Down, Home and End work too), press Enter to use one, or Esc to go back
to the menu. Your desktop stays as it is until you press Enter. For any other
theme, press Ctrl+Enter on its row under Appearance › Themes (or Tab, then
**Choose Wallpaper…**): Enter then switches to that theme with the wallpaper you
picked.

Press Tab on **Backgrounds** for **Next Background**, which goes to the next
wallpaper without the previews, and **Add Backgrounds…**, which opens the theme's
wallpaper folder. Wallpapers live in `~/.local/share/ondara/backgrounds/<theme>/`;
the installer copies the bundled ones from `themes/` there, leaving any files you
already have in place. Preferences can pick a background too, and **Add Image…**
there copies images into the folder.

### Omarchy themes

**Appearance › Import Omarchy Themes** in the Super menu brings in
[Omarchy](https://omarchy.org)'s themes: the official ones from Omarchy itself
(with their wallpapers) and the community themes listed in the Omarchy
manual's Extra Themes page. Import them all at once, or pick one under
**Official Themes** or **Community Themes**. **Refresh Theme List** checks for
new ones. Imported themes show up under Appearance › Themes like the bundled
ones. Each one's name starts with "Omarchy" (Omarchy Tokyo Night), and a
community theme that has the same name as an official one gets "(Community)"
after it, so nothing clashes.

Only a theme's colors (`colors.toml`, or `alacritty.toml` for older themes) and
its wallpapers are kept. Nothing from a theme's repository runs. The colors go
in `~/.local/share/ondara/themes/<id>/theme.json` and the wallpapers in
`~/.local/share/ondara/backgrounds/<id>/`. VS Code gets an extra
"Ondara Imported Theme" extension holding the imported theme you picked.

### Custom theme collections

Keep your own themes, extra wallpapers for Ondara's themes, and a list of
Omarchy themes in a git repository with an `ondara-themes.json` at its root
(the format is in
[ondara-custom-themes](https://github.com/tmac2k/ondara-custom-themes)). Put its
URL in Preferences › Appearance › Themes › **Custom themes repository**, such
as `git@github.com:you/your-themes.git`, then choose **Sync Custom Themes**
under Appearance › Import Omarchy Themes in the Super menu. Sync again after
changing the repository.

Git fetches it with your own setup (ssh keys, or a credential helper for
https), so the repository can be private; keep tokens out of the URL. Nothing
in it runs: Ondara reads the manifest, each theme's `colors.toml` and
`light.mode`, and images. New themes are installed as `custom-<folder>`, an
entry with `extends` adds its wallpapers to that theme's folder, and the
Omarchy themes it lists are imported like community ones.

Ondara remembers what a sync added in `~/.local/share/ondara/collections.json`.
The next sync removes what the repository no longer lists, and
**Remove Custom Themes** under Appearance › Uninstall Themes removes all of it.
A wallpaper or theme you already had, or added yourself, is never touched.

### Ondara themes in Omarchy

It works the other way too: every Ondara theme can be installed into
Omarchy, each named `ondara-<id>` (Ondara Shibuya) so none clashes with
Omarchy's own. On the Omarchy machine:

```sh
git clone --depth 1 https://github.com/tmac2k/ondara-themes.git
cd ondara-themes
python3 tools/export-omarchy.py ~/.config/omarchy/themes
```

Then pick one in Omarchy's theme menu (**Super + Ctrl + Shift + Space**), or
run `omarchy-theme-set ondara-shibuya`. Updating and removing them is in
[ondara-themes' README](https://github.com/tmac2k/ondara-themes#omarchy).

**Appearance › Uninstall Themes** removes one imported theme, or all of them
with **Uninstall All Themes**, along with their wallpapers. If the theme you're
using is removed, Ondara switches back to its default theme. The themes bundled
with Ondara can't be uninstalled.

## Numbered workspaces

By default Ondara gives you nine fixed, numbered workspaces. The top-bar
Activities dots become outlined numbers showing workspaces 1–5, the active
workspace, and every workspace with windows. Change the "always show" count in
the preferences. Click a number to switch to it, or click the active one to open
the overview. Super+1..9 take over from GNOME's "open the Nth dash app"
shortcuts. GNOME's workspace-switcher popup (the row of dots in the middle of
the screen) is hidden, since the top bar already shows where you are. Each of
these can be turned off in the preferences, and GNOME's original settings come
back when Ondara is disabled.

## Dock

The installer sets up a dock on the left edge of the screen that behaves like
Ubuntu's with "Auto-hide the Dock" on: it shows while the desktop has room for
it, and slides away when a window reaches it. Push the pointer against the left
edge to bring it back; in a virtual machine, where the pointer cannot push,
touching the edge is enough. With one centered column the dock stays up; once the
columns fill the screen it hides. The Show Apps button sits at the top of the
dock rather than the bottom.

Ubuntu already has Ubuntu Dock. Elsewhere (Debian, Fedora) the installer
installs Dash to Dock from your distro's packages, or from
[extensions.gnome.org](https://extensions.gnome.org/extension/307/dash-to-dock/)
into your extensions folder when there is no package or no sudo, and enables
it; log out and back in for it to appear. `--skip-apps` skips installing it. The installer sets
the dock's position, hiding and Show Apps placement on every run, so change them after it if you want
something else.

## Lock screen

GNOME turns the screen black almost as soon as it locks. Ondara keeps the lock
screen showing for 60 seconds first, and again for 60 seconds after any key
press or mouse move while locked. When the session goes idle (with GNOME's
"automatic screen lock delay" at 0), it locks and shows the lock screen
instead of fading to black. Change the delay in the preferences (Layout → Lock
screen); 0 brings back GNOME's behavior.

## Building

To install from a fresh clone:

```sh
git clone --recurse-submodules https://github.com/tmac2k/ondara-gnome.git
cd ondara-gnome
./install.sh
```

`themes/` is the [ondara-themes](https://github.com/tmac2k/ondara-themes)
submodule. The installer checks it out if the clone doesn't have it yet, or,
without git, downloads the release pinned in `themes.lock` and checks its
SHA-256. `scripts/pin-themes.sh X.Y.Z` moves to a newer themes release.

The installer asks what to set up, in three categories. Space turns a category
on or off; **Advanced** lists every item to turn on or off one by one. Software
that is already installed shows as "already installed" and is left alone.
Nothing changes until you confirm the review screen. It then asks for your
password once, if anything picked needs it (see [Without sudo](#without-sudo)),
and runs each part as one step: the step's latest output shows
underneath while it runs, and all of it goes to a log in `/tmp`.

| Category | Items |
|---|---|
| **Ondara Core** (on by default) | Ondara itself, its themes and wallpapers, JetBrainsMono Nerd Font, square window corners, Ghostty, the dock, turning off other tiling extensions, btop, htop, Starship |
| **Browsers** | Chromium as the default browser, Google Chrome |
| **Developer** | git, Vim, Neovim, Visual Studio Code |
| **Ubuntu Font** (off by default) | Ubuntu Sans as GNOME's interface, document and window-title font |

The menu starts with what you picked the last time you installed from it
(kept in `~/.local/state/ondara/choices`), so categories and items you turned
on stay on. Unchecking something later doesn't undo it; `./uninstall.sh` does.

Without a terminal, or for scripts, pass `--yes` to install Ondara Core
without asking, or `--only core,browsers,developer,ubuntu-font` to pick categories.
`--skip-apps` installs no software (only the extension, its themes and
wallpapers, and turning off other tilers), and `--keep-other-tilers` leaves
other tiling extensions on. `--no-sudo` installs only into your home folder.

### Without sudo

Ondara itself, its themes and wallpapers, both fonts, square corners, the dock
and Starship never need sudo. Software from your package manager does. With
`--no-sudo`, or on its own when `sudo` isn't installed or there is neither a
terminal to ask for the password nor sudo that works without one, the
installer never asks for it:

- **btop** and **Neovim** come from their GitHub releases, and **VS Code** from
  Microsoft's `.tar.gz`, each after checking its SHA-256, into
  `~/.local/opt/<name>`, with the command linked in `~/.local/bin` and a
  desktop entry for btop and VS Code in `~/.local/share/applications`. They
  don't update with the system; uninstall and install again for a newer one.
- **Ghostty** and **Chromium** that are already installed become your default
  terminal and browser; the system-wide `x-terminal-emulator` and
  `x-www-browser` stay as they are.
- **Ghostty**, **Chromium** and **Google Chrome** when they aren't installed,
  and **htop**, **git** and **Vim**, show as "needs sudo to install" and are
  left out.

Apps in `~/.local/bin` need it on your `PATH`, as Ubuntu's and Fedora's
default shell profiles put it once the folder exists; log out and back in after
the first install there.

What each part does:

- **Ondara** is built here from the TypeScript sources with Node.js 18+. If
  that's missing, the installer downloads a pinned Node.js 22 from
  nodejs.org into `~/.cache/ondara/node` after checking its SHA-256, and uses
  it only for the build: it isn't put on your `PATH`, and it needs no sudo. The
  installed extension doesn't use Node.
- **Themes and wallpapers** copies the bundled wallpapers to
  `~/.local/share/ondara/backgrounds/`, gives btop a transparent background,
  gives GNOME Terminal Ghostty's font and transparency, and applies the theme
  you picked to the apps installed in the same run.
- **JetBrainsMono Nerd Font** 3.5.1 goes into
  `~/.local/share/fonts/ondara-jetbrainsmono-nerd/`, after checking the
  download's SHA-256. Ghostty, the top bar and the Super menu use it; everything
  else keeps your distribution's fonts.
- **Ubuntu Sans** 1.006, Canonical's Ubuntu font, goes into
  `~/.local/share/fonts/ondara-ubuntu-sans/` from its GitHub release, after
  checking the download's SHA-256 (Debian packages it only in non-free). It
  becomes GNOME's interface and document font (Ubuntu Sans 11) and window-title
  font (Ubuntu Sans Bold 11), as on Ubuntu. GNOME's monospace font and the
  places that use the Nerd Font keep theirs. A font you pick afterwards stays.
- **Square window corners**: GTK 4, libadwaita and GTK 3 apps round their
  windows' corners, which leaves a gap under the square focus border. A marked
  block in `~/.config/gtk-4.0/gtk.css` and `~/.config/gtk-3.0/gtk.css` squares
  them in apps you open from then on. Delete the block to get rounded corners back.
- **Ghostty** is what Super+Enter opens. It comes from your package manager,
  or on Debian and Ubuntu the community `.deb` from
  [ghostty-ubuntu](https://github.com/mkasberg/ghostty-ubuntu), on Fedora the
  [scottames/ghostty](https://copr.fedorainfracloud.org/coprs/scottames/ghostty/)
  COPR (which uninstall.sh removes with Ghostty), or else its snap. It gets the
  Nerd Font at 12pt, a 20px background blur, 75% opacity, and no title bar
  (`window-decoration = none`; move a window with Super+drag; Floating mode
  brings the title bar back) with 12px of
  balanced padding inside, each only when your Ghostty config doesn't set it
  already. It becomes the
  default terminal (`~/.config/xdg-terminals.list`, GNOME's default-terminal
  setting, and on Debian and Ubuntu `x-terminal-emulator`) and is pinned to the
  dock. This happens once, so a terminal you pick afterwards stays, and so does
  Ghostty off the dock if you unpin it. Ghostty needs OpenGL 4.3; where the GPU
  can't provide it (the virtual GPUs in VMware and VirtualBox offer 4.1, and
  Ghostty quits at launch with `failed to create EGL context`), it renders in
  software instead: `LIBGL_ALWAYS_SOFTWARE=1` goes in a drop-in for its systemd
  user service and in a copy of its desktop entry in
  `~/.local/share/applications`. Running `ghostty` from a shell yourself there
  needs the same variable.
- **Dock**: see [Dock](#dock).
- **Starship** comes from your package manager, or its own installer into
  `~/.local/bin`, and its prompt is turned on in `~/.bashrc` in the theme's
  colors.
- **Chromium** comes from your distro's packages, or the snap on Ubuntu, which
  ships it only as a snap. It becomes the default browser (in
  `~/.config/mimeapps.list`, and on Debian and Ubuntu `x-www-browser`) and goes
  first in the dock, once, like Ghostty.
- **Google Chrome** comes from Google's `.deb` (Debian, Ubuntu) or `.rpm`
  (Fedora, openSUSE), which adds Google's repository so system updates keep it
  current. On Arch it's built from the `google-chrome` AUR package, through paru
  or yay if you have one, otherwise with `makepkg`. Chrome is x86_64 only.
- **git, Vim and Neovim** come from your package manager. Vim and Neovim pick
  up the theme as the `ondara` colorscheme.
- **Visual Studio Code** comes from Microsoft's package repository, which the
  installer adds (with Microsoft's signing key) on Debian, Ubuntu, Fedora and
  openSUSE, so system updates keep it current. On Arch it's built from the
  `visual-studio-code-bin` AUR package; elsewhere it's the `code` snap. Its
  colors follow the theme through a bundled color-theme extension.

To update after pulling or changing the code, run `./install.sh` again.
It rebuilds, replaces the installed copy, and keeps Ondara enabled. GNOME
Shell keeps extension code in memory, so log out and back in (Wayland) or
restart the shell with Alt+F2 → `r` (X11) to load the new version.

To uninstall:

```sh
./uninstall.sh
```

In a terminal it first shows what it will do, and asks whether to remove the
software `install.sh` installed too. It turns Ondara off, which puts back the GNOME shortcuts and workspace
settings it changed, and deletes the extension and its settings. It takes
Ondara's themes back out of Ghostty, GNOME Terminal, Ptyxis, btop, Starship,
Vim, Neovim and VS Code, resets any GNOME font an older version set to the Nerd
Font if it still holds it, puts back the GNOME fonts Ubuntu Sans replaced, takes the square-corners block out of `gtk.css`, deletes its folder icon themes, puts back the default terminal you had if it is still Ghostty and the default browser if it is still Chromium, takes Chromium back off the dock, and deletes Ondara's wallpapers, imported themes, Nerd Font
and Ubuntu Sans. Wallpapers you added yourself stay unless you pass `--purge`.

Every other setting Ondara changes goes back to what it was before Ondara
first changed it: GNOME's light or dark style, accent color, icon theme and wallpaper, the
dock's position, hiding, transparency and icon size, GNOME Terminal's and Ptyxis's
colors, the lines Ondara set in Ghostty's, btop's and htop's configs (font,
size, blur, opacity, window decoration, padding, theme, background, color scheme) and VS Code's color
theme. Ondara records each one's earlier value in `~/.local/state/ondara/`
when it first changes it. A setting you have changed yourself since stays as
you set it. Settings changed by versions of Ondara from before it kept these
records stay as they are.

It then removes the software `install.sh` installed, if you agree. The
installer lists each package, snap, file and package source it installs in
`~/.local/state/ondara/installed`, and only what is listed there is removed:
software that was already on your computer stays, and so does a listed package
that something you installed yourself depends on. On Debian and Ubuntu it also
finds what versions of the installer from before this list installed, from
apt's log (`/var/log/apt/history.log`): packages from transactions you ran
with exactly the installer's `apt-get install -y` command. Your settings and
data for the removed apps stay. A package source the installer added (Microsoft's
for VS Code, the Ghostty COPR) goes once its app is gone. Pass `--yes` to remove without being asked,
`--keep-apps` to keep the software, or `--dry-run` to see what would happen
without changing anything.

For development, you need Node.js 18+ with npm, `glib-compile-schemas`, and
`gnome-extensions`:

```sh
git submodule update --init   # themes/ (ondara-themes), if you cloned without it
npm install
npm test             # unit tests for the pure layout engine (Vitest)
npm run typecheck    # tsc against @girs GNOME typings
npm run build        # compile to build/ (and generate src/core/menu/bundled-themes.ts from themes/)
npm run install-ext  # same as ./install.sh
npm run pack         # zip for extensions.gnome.org, written to dist/
```

On Wayland the Shell only loads a newly installed extension after you log
out and back in. After that:

```sh
gnome-extensions enable ondara@tmac2k.github.io
```

### Testing in a nested Shell

```sh
npm run install-ext
scripts/nested.sh
```

This starts `gnome-shell --devkit` on GNOME 49+, which needs the Mutter devkit
(Ubuntu package `mutter-dev-bin`), or `--nested --wayland` on 46–48. The
nested session keeps its settings in a separate dconf database, so it can't
change your real session. To follow the logs, run `journalctl -f -o cat /usr/bin/gnome-shell`.

### Screenshots

```sh
npm run screenshots -- --themes dracula,lavender-dawn
```

This builds the extension, runs a headless GNOME Shell (nothing appears on
screen), and saves a desktop, a Files and Neovim window, and the Super menu
for each theme, plus the menu's Themes and Keybinds pages and the overview,
to `screenshots/` (gitignored). Leave out `--themes` to capture every bundled
theme (about 6 MB each). The session runs with a throwaway home, config and
dconf, so it can't touch your own settings, apps or disks. See
`scripts/screenshots.sh --help` for the other options.

## Conflicts

Other tiling extensions fight Ondara over windows and Super+arrow keys.
`./install.sh` disables any it finds enabled and prints how to turn
each back on: **Tiling Assistant** (on by default on Ubuntu), Forge,
Pop Shell, Tiling Shell and gTile. To leave them alone, run
`./install.sh --keep-other-tilers`. Ondara warns
you if one of them is still enabled. Ondara can't be installed or run while
PaperWM is running: `./install.sh` stops, and the extension stays inactive,
until you turn PaperWM off.

On enable, Ondara does four things to GNOME's settings:

- Removes its own accelerators from any GNOME shortcut that uses them. For
  example, Super+Left is normally `toggle-tiled-left`.
- Adds Ctrl+Super+Left/Right to GNOME's `switch-to-workspace-*` keys, and
  Ctrl+Shift+Super+Left/Right to `move-to-workspace-*`.
- Turns off edge tiling.
- Saves a backup of everything it changed to its own GSettings.

On disable it restores all of it. It also restores leftover backups on the
next enable, in case the Shell crashed.

## Layout

```
src/
  extension.ts        enable()/disable()
  tiling.ts           TilingManager: wires Mutter events and keys to the model
  core/               pure: no gi:// imports, unit-tested in Node
    model.ts          Strip / Column / Tile, serialization
    ops.ts            focus, tuck/expel, swap, resize, insert/remove
    layout.ts         model + work area -> target rects + scroll; off-screen parking
    rules.ts          float rules, width specs
    accel.ts          accelerator normalization for conflict handling
  adapters/
    apply.ts          target rects -> move_resize_frame + actor translation animation
    windows.ts        window classification and signal tracking
    workspaces.ts     strips per workspace × monitor
    keybindings.ts    our keys, conflicts, workspace keys, edge tiling
    imported-themes.ts  imported and custom themes on disk, and the cached list of importable ones
    overview.ts       workspace-switch animation and popup patches, overview/lock state
    lock-screen.ts    keeps the lock screen visible before the screen goes black
    settings.ts       typed GSettings
    compat.ts         feature-detected Mutter API differences
  ui/
    border.ts         focus border
    indicator.ts      optional top-bar minimap
  prefs.ts            libadwaita preferences
schemas/              GSettings schema
```

### Off-screen windows

Mutter keeps at least `clamp(width/4, 10, 75)` px of every window on screen.
Ondara handles this by "parking" a window whose target position Mutter would
clamp. The real frame stays inside the monitor and the window actor is
translated, so the window still appears where the layout wants it. A window
that's fully off-screen is hidden. A window that would spill onto a
neighboring monitor is clipped to its own monitor, and its frame never leaves
that monitor, so Mutter never reassigns it. Scrolling animates the actor
translation.

## Known limitations

- Window-capture screen sharing may show off-screen windows as black or stale.
- Restoring the layout after logging out and back in isn't implemented yet
  (v1.1). It is kept across disable/enable and screen locks.
- Tabbed columns (Super+W) and a custom overview layout are on the roadmap (§10).

## License

Copyright (C) 2026 tmac2k

Ondara is free software: you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation, either version 2 of the License, or (at your option) any later
version. See [LICENSE](LICENSE) for the full text.

Ondara is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR
A PARTICULAR PURPOSE.

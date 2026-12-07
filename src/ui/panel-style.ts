// A light theme gets a light top bar: the theme's background behind dark
// text. The overview and the lock screen keep GNOME's own see-through bar.

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import type {Palette} from '../core/menu/palette.js';
import {panelCss, popupCss} from '../core/menu/popup-css.js';

const LIGHT = 'ondara-light-panel';
const POPUP = 'ondara-popup';
const POPUP_LIGHT = 'ondara-popup-light';

interface PopupMenu {
    actor: St.Widget;
}

export class PanelStyle {
    private _palette: () => Palette | null;
    private _signals: [{disconnect(id: number): void}, number][] = [];
    private _overview = false;
    /** The generated popup stylesheet now loaded into the shell theme. */
    private _sheet: Gio.File | null = null;
    /** The St.Theme `_sheet` was loaded into. */
    private _sheetTheme: St.Theme | null = null;
    private _sheetCss = '';
    private _sheetSerial = 0;
    /** True while _loadSheet changes the theme's sheets (they emit 'changed'). */
    private _loading = false;

    /** `palette` gives the chosen theme, or null when none was picked. */
    constructor(palette: () => Palette | null) {
        this._palette = palette;
    }

    enable(): void {
        if (this._signals.length)
            return;
        this._overview = Main.overview.visible;
        this._connect(Main.overview, 'showing', () => {
            this._overview = true;
            this.refresh();
        });
        this._connect(Main.overview, 'hiding', () => {
            this._overview = false;
            this.refresh();
        });
        this._connect(Main.sessionMode, 'updated', () => this.refresh());
        // GNOME switching light/dark builds a new shell theme and copies our
        // sheet into it; reload ours there so the copy is swapped, not stacked.
        // Loading or unloading our own sheet also emits 'changed', so only a
        // different theme object counts; otherwise this would recurse forever.
        this._connect(St.ThemeContext.get_for_stage(global.stage), 'changed', () => {
            if (this._loading)
                return;
            const theme = St.ThemeContext.get_for_stage(global.stage).get_theme();
            if (theme === this._sheetTheme)
                return;
            this._sheet = null;
            this._sheetTheme = null;
            this._sheetCss = '';
            this.refresh();
        });
        this.refresh();
    }

    disable(): void {
        for (const [obj, id] of this._signals)
            obj.disconnect(id);
        this._signals = [];
        this._set(false);
        this._popups(null);
        this._loadSheet(null);
    }

    /** Re-read the theme (call after it changes). */
    refresh(): void {
        if (!this._signals.length)
            return;
        const p = this._palette();
        const light = p?.mode === 'light' && !this._overview && !Main.sessionMode.isLocked;
        this._set(light);
        this._loadSheet(p ? popupCss(p) + panelCss(p) : null);
        this._popups(p);
    }

    /** Swap the generated popup stylesheet for `css` (null removes it). */
    private _loadSheet(css: string | null): void {
        if (css === this._sheetCss && (css === null || this._sheet))
            return;
        this._loading = true;
        try {
            this._swapSheet(css);
        } finally {
            this._loading = false;
        }
    }

    private _swapSheet(css: string | null): void {
        const theme = St.ThemeContext.get_for_stage(global.stage).get_theme();
        // Every popup sheet of ours in this theme goes, not just the last one we
        // loaded: GNOME carries sheets over into each new theme it builds.
        const dir = GLib.build_filenamev([GLib.get_user_cache_dir(), 'ondara']);
        for (const file of theme.get_custom_stylesheets()) {
            if (file.get_parent()?.get_path() !== dir || !file.get_basename()?.startsWith('popups-'))
                continue;
            theme.unload_stylesheet(file);
            try {
                file.delete(null);
            } catch {
                // Already gone.
            }
        }
        if (this._sheet) {
            try {
                this._sheet.delete(null);
            } catch {
                // Already gone.
            }
        }
        this._sheet = null;
        this._sheetTheme = null;
        this._sheetCss = '';
        if (!css)
            return;
        try {
            GLib.mkdir_with_parents(dir, 0o755);
            // A fresh name each time, so St never reuses a stale parse of the file.
            const file = Gio.File.new_for_path(GLib.build_filenamev([dir, `popups-${++this._sheetSerial}.css`]));
            file.replace_contents(new TextEncoder().encode(css), null, false,
                Gio.FileCreateFlags.REPLACE_DESTINATION, null);
            this._sheet = file;
            this._sheetTheme = theme;
            this._sheetCss = css;
            theme.load_stylesheet(file);
        } catch (e) {
            this._sheet = null;
            this._sheetTheme = null;
            this._sheetCss = '';
            console.error(`Ondara: could not load the popup stylesheet: ${e}`);
        }
    }

    /** The top bar's menus (system status, calendar, ...) take the theme's colors. */
    private _popups(p: Palette | null): void {
        const area = Main.panel.statusArea as unknown as Record<string, {menu?: PopupMenu} | undefined>;
        for (const button of Object.values(area)) {
            const actor = button?.menu?.actor;
            if (!actor)
                continue;
            actor.remove_style_class_name(POPUP);
            actor.remove_style_class_name(POPUP_LIGHT);
            if (!p) {
                actor.set_style(null);
                continue;
            }
            const c = p.colors;
            actor.add_style_class_name(POPUP);
            if (p.mode === 'light')
                actor.add_style_class_name(POPUP_LIGHT);
            actor.set_style(
                `-arrow-background-color: ${c.background}; -arrow-border-color: ${c.line_highlight_border}; ` +
                `color: ${c.foreground};`);
        }
    }

    /** The light bar is a class only; its background is in the generated sheet (see panelCss). */
    private _set(light: boolean): void {
        if (light)
            Main.panel.add_style_class_name(LIGHT);
        else
            Main.panel.remove_style_class_name(LIGHT);
    }

    private _connect(obj: object, signal: string, cb: () => void): void {
        const o = obj as {connect(s: string, cb: () => void): number; disconnect(id: number): void};
        this._signals.push([o, o.connect(signal, cb)]);
    }
}

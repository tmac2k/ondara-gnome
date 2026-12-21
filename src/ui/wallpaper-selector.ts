// The wallpaper selector: a theme's wallpapers as large previews across the
// monitor, one in the middle and the rest in slices beside it, like Omarchy's.
// The arrow keys go through them, Enter uses the one in the middle, and Esc
// goes back to the Super menu. The desktop is not touched until Enter.

import cairo from 'cairo';
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Shell from 'gi://Shell';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {carouselSlots, centerSize, loadOrder, slotAt, stepClamped, stepWrapping, type Slot} from '../core/menu/carousel.js';
import {menuColors, withAlpha, type Palette} from '../core/menu/palette.js';
import {drawPreviews} from './wallpaper-draw.js';

const FONT = 'JetBrainsMono Nerd Font, JetBrainsMono NF, JetBrains Mono, monospace';
const BORDER = 4;
/** Page Up and Page Down go this far. */
const PAGE = 5;
/** Previews made at the same time, each in its own process. */
const WORKERS = 3;
/** Previews this far from the selected one are loaded; past KEEP they are dropped again. */
const RADIUS = 9;
const KEEP = 14;
/** No preview is made wider than this, whatever the monitor. */
const MAX_PIXELS = 1920;

export interface WallpaperChoice {
    /** An image, or null for the theme's solid background color. */
    path: string | null;
    title: string;
}

export interface SelectorRequest {
    palette: Palette;
    choices: WallpaperChoice[];
    /** The choice to start on. */
    selected: number;
    onChoose(choice: WallpaperChoice): void;
    /** Esc. */
    onBack(): void;
}

/** preview-image.js, next to the extension's code. */
function helperPath(): string {
    return Gio.File.new_for_uri(import.meta.url).get_parent()!.get_parent()!.get_child('preview-image.js').get_path()!;
}

export class WallpaperSelector {
    private _request: SelectorRequest | null = null;
    private _backdrop: St.Widget | null = null;
    private _area: St.DrawingArea | null = null;
    private _caption: St.BoxLayout | null = null;
    private _title: St.Label | null = null;
    private _hint: St.Label | null = null;
    private _grab: Clutter.Grab | null = null;
    private _sessionId = 0;
    private _monitorsId = 0;
    private _selected = 0;
    private _slots: Slot[] = [];
    private _size = {width: 0, height: 0};
    private _center = {width: 0, height: 0};
    private _scale = 1;
    private _surfaces = new Map<number, cairo.ImageSurface>();
    private _failed = new Set<number>();
    private _loading = new Map<number, Gio.Subprocess>();
    private _folder: string | null = null;
    /** Bumped on every open and close, so a late preview never lands in another session. */
    private _session = 0;

    get isOpen(): boolean {
        return this._backdrop !== null;
    }

    open(request: SelectorRequest): void {
        this.close();
        const monitor = Main.layoutManager.currentMonitor ?? Main.layoutManager.primaryMonitor;
        if (Main.sessionMode.isLocked || request.choices.length === 0 || !monitor)
            return;
        this._session++;
        this._request = request;
        this._selected = stepClamped(request.choices.length, request.selected, 0);
        this._size = {width: monitor.width, height: monitor.height};
        this._center = centerSize(monitor.width, monitor.height);
        try {
            this._build(monitor.x, monitor.y);
            this._folder = GLib.dir_make_tmp('ondara-previews-XXXXXX');
            this._update();
        } catch (e) {
            logError(e as Error, '[Ondara] opening the wallpaper selector');
            this.close();
        }
    }

    close(): void {
        this._session++;
        if (this._sessionId) {
            Main.sessionMode.disconnect(this._sessionId);
            this._sessionId = 0;
        }
        if (this._monitorsId) {
            Main.layoutManager.disconnect(this._monitorsId);
            this._monitorsId = 0;
        }
        if (this._grab) {
            Main.popModal(this._grab);
            this._grab = null;
        }
        for (const proc of this._loading.values())
            proc.force_exit();
        this._loading.clear();
        this._backdrop?.destroy();
        this._backdrop = null;
        this._area = null;
        this._caption = null;
        this._title = this._hint = null;
        this._surfaces.clear();
        this._failed.clear();
        this._slots = [];
        this._request = null;
        this._removeFolder();
    }

    // ------------------------------------------------------------ building

    private _build(x: number, y: number): void {
        const c = menuColors(this._request!.palette);
        // Covers every monitor, so a click anywhere outside the previews closes it.
        this._backdrop = new St.Widget({
            name: 'ondara-wallpaper-selector', reactive: true, can_focus: true,
            x: 0, y: 0, width: global.stage.width, height: global.stage.height,
        });
        Main.layoutManager.uiGroup.add_child(this._backdrop);

        this._area = new St.DrawingArea({x, y, width: this._size.width, height: this._size.height});
        this._area.connect('repaint', () => this._repaint());
        this._backdrop.add_child(this._area);
        this._scale = Math.max(1, Math.min(this._area.get_resource_scale(), MAX_PIXELS / this._center.width));

        this._caption = new St.BoxLayout({
            style: `background-color: ${withAlpha(c.background, 0.97)}; border: 2px solid ${c.border[0]};` +
                `padding: 10px 20px; spacing: 24px; font-family: ${FONT};`,
        });
        this._title = new St.Label({style: `color: ${c.foreground}; font-size: 17px;`, y_align: Clutter.ActorAlign.CENTER});
        this._hint = new St.Label({style: `color: ${c.hint}; font-size: 13px;`, y_align: Clutter.ActorAlign.CENTER});
        this._caption.add_child(this._title);
        this._caption.add_child(this._hint);
        this._backdrop.add_child(this._caption);

        const press = (event: Clutter.Event) => {
            const [px, py] = event.get_coords();
            this._press(px - x, py - y);
            return Clutter.EVENT_STOP;
        };
        this._backdrop.connect('button-press-event', (_a: Clutter.Actor, event: Clutter.Event) => press(event));
        this._backdrop.connect('touch-event', (_a: Clutter.Actor, event: Clutter.Event) =>
            event.type() === Clutter.EventType.TOUCH_BEGIN ? press(event) : Clutter.EVENT_PROPAGATE);
        this._backdrop.connect('key-press-event', (_a: Clutter.Actor, event: Clutter.Event) => this._onKey(event.get_key_symbol()));

        this._grab = Main.pushModal(this._backdrop, {actionMode: Shell.ActionMode.POPUP});
        this._backdrop.grab_key_focus();
        this._sessionId = Main.sessionMode.connect('updated', () => {
            if (Main.sessionMode.isLocked)
                this.close();
        });
        this._monitorsId = Main.layoutManager.connect('monitors-changed', () => this.close());
    }

    // ------------------------------------------------------------ input

    private _onKey(key: number): boolean {
        const count = this._request?.choices.length ?? 0;
        switch (key) {
        case Clutter.KEY_Left:
        case Clutter.KEY_KP_Left:
        case Clutter.KEY_Up:
        case Clutter.KEY_KP_Up:
        case Clutter.KEY_ISO_Left_Tab:
        case Clutter.KEY_h:
        case Clutter.KEY_k:
            this._select(stepWrapping(count, this._selected, -1));
            break;
        case Clutter.KEY_Right:
        case Clutter.KEY_KP_Right:
        case Clutter.KEY_Down:
        case Clutter.KEY_KP_Down:
        case Clutter.KEY_Tab:
        case Clutter.KEY_l:
        case Clutter.KEY_j:
            this._select(stepWrapping(count, this._selected, 1));
            break;
        case Clutter.KEY_Page_Up:
            this._select(stepClamped(count, this._selected, -PAGE));
            break;
        case Clutter.KEY_Page_Down:
            this._select(stepClamped(count, this._selected, PAGE));
            break;
        case Clutter.KEY_Home:
            this._select(0);
            break;
        case Clutter.KEY_End:
            this._select(count - 1);
            break;
        case Clutter.KEY_Return:
        case Clutter.KEY_KP_Enter:
        case Clutter.KEY_ISO_Enter:
        case Clutter.KEY_space:
            this._choose();
            break;
        case Clutter.KEY_Escape:
        case Clutter.KEY_BackSpace: {
            const back = this._request?.onBack;
            this.close();
            back?.();
            break;
        }
        default:
            return Clutter.EVENT_PROPAGATE;
        }
        return Clutter.EVENT_STOP;
    }

    private _press(x: number, y: number): void {
        const slot = slotAt(this._slots, x, y);
        if (!slot)
            this.close();
        else if (slot.index === this._selected)
            this._choose();
        else
            this._select(slot.index);
    }

    private _select(index: number): void {
        if (index === this._selected)
            return;
        this._selected = index;
        this._update();
    }

    private _choose(): void {
        const request = this._request;
        const choice = request?.choices[this._selected];
        this.close();
        if (!request || !choice)
            return;
        try {
            request.onChoose(choice);
        } catch (e) {
            logError(e as Error, '[Ondara] choosing a wallpaper');
            Main.notify('Ondara', `Couldn't set that wallpaper: ${(e as Error).message ?? e}`);
        }
    }

    // ------------------------------------------------------------ drawing

    private _update(): void {
        const request = this._request;
        if (!request || !this._caption || !this._area)
            return;
        const count = request.choices.length;
        this._slots = carouselSlots(count, this._selected, this._size.width, this._size.height);
        this._title!.text = request.choices[this._selected].title;
        this._hint!.text = `${request.palette.name} · ${this._selected + 1}/${count}   ←→ browse   ↵ use   esc back`;
        const [, width] = this._caption.get_preferred_width(-1);
        this._caption.set_position(
            Math.round(this._area.x + (this._size.width - width) / 2),
            Math.round(this._area.y + (this._size.height + this._center.height) / 2 + 20));
        this._area.queue_repaint();
        this._load();
    }

    private _repaint(): void {
        const request = this._request;
        if (!this._area || !request)
            return;
        const cr = this._area.get_context();
        try {
            const c = menuColors(request.palette);
            drawPreviews(cr, this._slots, this._selected,
                i => ({surface: this._surfaces.get(i) ?? null, color: request.palette.colors.background}),
                {border: c.border[0], sliceBorder: c.muted, borderWidth: BORDER, center: this._center, scale: this._scale});
        } finally {
            // GJS only frees a cairo context's memory promptly when told to.
            cr.$dispose();
        }
    }

    // ------------------------------------------------------------ previews

    /** Start on the previews that are missing, nearest to the selected one first. */
    private _load(): void {
        const request = this._request;
        if (!request || !this._folder)
            return;
        for (const index of [...this._surfaces.keys()]) {
            if (Math.abs(index - this._selected) > KEEP)
                this._surfaces.delete(index);
        }
        for (const index of loadOrder(request.choices.length, this._selected, RADIUS)) {
            if (this._loading.size >= WORKERS)
                return;
            const path = request.choices[index].path;
            if (path && !this._surfaces.has(index) && !this._loading.has(index) && !this._failed.has(index))
                this._loadOne(index, path);
        }
    }

    private _loadOne(index: number, path: string): void {
        const session = this._session;
        const target = GLib.build_filenamev([this._folder!, `${index}.png`]);
        const size = [this._center.width, this._center.height].map(n => String(Math.round(n * this._scale)));
        let proc: Gio.Subprocess;
        try {
            proc = Gio.Subprocess.new(['gjs', '-m', helperPath(), path, target, ...size], Gio.SubprocessFlags.STDERR_PIPE);
        } catch (e) {
            logError(e as Error, '[Ondara] wallpaper previews');
            this._failed.add(index);
            return;
        }
        this._loading.set(index, proc);
        proc.communicate_utf8_async(null, null, (_p, result) => {
            let error: unknown = null;
            try {
                const [, , stderr] = proc.communicate_utf8_finish(result);
                if (!proc.get_successful())
                    error = new Error(stderr?.trim().split('\n')[0] || 'preview failed');
            } catch (e) {
                error = e;
            }
            if (session !== this._session) {
                // Closed meanwhile, and close() may have run before this file was written.
                GLib.unlink(target);
                GLib.rmdir(GLib.path_get_dirname(target));
                return;
            }
            this._loading.delete(index);
            try {
                if (error)
                    throw error;
                this._surfaces.set(index, cairo.ImageSurface.createFromPNG(target));
                GLib.unlink(target);
                if (this._slots.some(s => s.index === index))
                    this._area?.queue_repaint();
            } catch (e) {
                logError(e as Error, `[Ondara] no preview of ${path}`);
                this._failed.add(index);
            }
            this._load();
        });
    }

    /** Previews are only files while they move from the helper to the shell. */
    private _removeFolder(): void {
        const folder = this._folder;
        this._folder = null;
        if (!folder)
            return;
        try {
            const dir = Gio.File.new_for_path(folder);
            const files = dir.enumerate_children('standard::name', Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS, null);
            let info: Gio.FileInfo | null;
            while ((info = files.next_file(null)) !== null)
                GLib.unlink(GLib.build_filenamev([folder, info.get_name()]));
            files.close(null);
            GLib.rmdir(folder);
        } catch (e) {
            logError(e as Error, '[Ondara] removing wallpaper previews');
        }
    }
}

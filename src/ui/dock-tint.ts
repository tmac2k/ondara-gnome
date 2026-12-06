// Recolors the dock's app icons in the theme's accent: a duotone shader on
// each icon, mapping a pixel's brightness from the theme's shadow color to
// its highlight color (core/dock-tint.ts). Works on Ubuntu Dock, Dash to
// Dock and the overview's own dash, for any app's icon.
//
// The effect goes on each icon's `_iconBin` (GNOME's BaseIcon), not on the
// icon itself: BaseIcon swaps in a new St.Icon whenever the size or icon
// theme changes, but keeps the bin. The running-app dots, badges and
// tooltips are separate actors and keep their own colors.
//
// Docks come and go (Dash to Dock rebuilds them when monitors or its
// settings change) and so do icons (apps opening, closing, pinned), so
// this watches the chrome layer for new docks and each dash's icon box
// for new icons, and rescans once per idle.

import Clutter from 'gi://Clutter';
import Cogl from 'gi://Cogl';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Shell from 'gi://Shell';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {dockTint, rgbFloats, type DockTint as Tint} from '../core/dock-tint.js';
import type {Palette} from '../core/menu/palette.js';

const EFFECT_NAME = 'ondara-dock-tint';
const DOCK_NAME = 'dashtodockContainer';

const DECLARATIONS = `
uniform vec3 shadow_color;
uniform vec3 highlight_color;
`;

// cogl_color_out arrives as the icon's premultiplied texel.
const CODE = `
float a = cogl_color_out.a;
if (a > 0.0) {
    vec3 rgb = cogl_color_out.rgb / a;
    float l = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    l = smoothstep(0.04, 0.96, l);
    cogl_color_out.rgb = mix(shadow_color, highlight_color, l) * a;
}
`;

// Shell.GLSLEffect rather than Clutter.ShaderEffect: ShaderEffect's
// snippet vfunc (get_static_snippet) only exists on newer Mutter, and
// registering a class that overrides a missing vfunc throws, taking the
// whole extension down. GLSLEffect is what GNOME's own lightbox uses.
// GNOME 46 names the hook enum Shell.SnippetHook; later ones use Cogl's.
const FRAGMENT_HOOK: Cogl.SnippetHook =
    (Shell as unknown as {SnippetHook?: {FRAGMENT: Cogl.SnippetHook}}).SnippetHook?.FRAGMENT ??
    Cogl.SnippetHook.FRAGMENT;

const DuotoneEffect = GObject.registerClass(
class DuotoneEffect extends Shell.GLSLEffect {
    private _shadowLoc = -1;
    private _highlightLoc = -1;

    vfunc_build_pipeline(): void {
        this.add_glsl_snippet(FRAGMENT_HOOK, DECLARATIONS, CODE, false);
    }

    setTint(t: Tint): void {
        if (this._shadowLoc < 0) {
            this._shadowLoc = this.get_uniform_location('shadow_color');
            this._highlightLoc = this.get_uniform_location('highlight_color');
        }
        this.set_uniform_float(this._shadowLoc, 3, rgbFloats(t.shadow));
        this.set_uniform_float(this._highlightLoc, 3, rgbFloats(t.highlight));
        this.queue_repaint();
    }
});

type Duotone = InstanceType<typeof DuotoneEffect>;

/** What this reads off GNOME's and Dash to Dock's JS objects. */
interface DashLike extends Clutter.Actor {
    _box?: Clutter.Actor;
}
interface IconLike extends Clutter.Actor {
    _iconBin?: Clutter.Actor;
}

export class DockTint {
    private _palette: () => Palette | null;
    private _wanted: () => boolean;
    private _signals: [{disconnect(id: number): void}, number][] = [];
    /** Dash icon boxes being watched for new icons, with their handler. */
    private _boxes = new Map<Clutter.Actor, number[]>();
    /** Icon bins carrying our effect. */
    private _bins = new Set<Clutter.Actor>();
    private _idle = 0;
    private _enabled = false;

    /** `palette` gives the chosen theme; `wanted` whether tinting is turned on. */
    constructor(palette: () => Palette | null, wanted: () => boolean) {
        this._palette = palette;
        this._wanted = wanted;
    }

    enable(): void {
        if (this._enabled)
            return;
        this._enabled = true;
        const group = Main.layoutManager.uiGroup;
        this._signals.push([group, group.connect('child-added', (_g: Clutter.Actor, child: Clutter.Actor) => {
            if (child.name === DOCK_NAME)
                this._queueScan();
        })]);
        this.refresh();
    }

    disable(): void {
        if (!this._enabled)
            return;
        this._enabled = false;
        for (const [obj, id] of this._signals)
            obj.disconnect(id);
        this._signals = [];
        if (this._idle) {
            GLib.source_remove(this._idle);
            this._idle = 0;
        }
        this._clear();
    }

    /** Re-read the theme and the setting (call after either changes). */
    refresh(): void {
        if (!this._enabled)
            return;
        if (!this._tint()) {
            this._clear();
            return;
        }
        this._scan();
    }

    private _tint(): Tint | null {
        const p = this._palette();
        return p && this._wanted() ? dockTint(p) : null;
    }

    private _queueScan(): void {
        if (this._idle)
            return;
        this._idle = GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
            this._idle = 0;
            try {
                this._scan();
            } catch (e) {
                logError(e as Error, '[Ondara] dock tint');
            }
            return GLib.SOURCE_REMOVE;
        });
    }

    /** Every dash on screen: the overview's, and each Dash to Dock / Ubuntu Dock. */
    private _dashes(): DashLike[] {
        const dashes: DashLike[] = [];
        const overviewDash = (Main.overview as unknown as {dash?: DashLike}).dash;
        if (overviewDash)
            dashes.push(overviewDash);
        for (const child of Main.layoutManager.uiGroup.get_children()) {
            if (child.name !== DOCK_NAME)
                continue;
            const dash = (child as unknown as {dash?: DashLike}).dash;
            if (dash)
                dashes.push(dash);
        }
        return dashes;
    }

    private _scan(): void {
        const tint = this._tint();
        if (!this._enabled || !tint)
            return;
        for (const dash of this._dashes()) {
            this._watchBox(dash._box);
            this._tintWithin(dash, tint);
        }
    }

    /** New icons land in the dash's box; rescan when one does. */
    private _watchBox(box: Clutter.Actor | undefined): void {
        if (!box || this._boxes.has(box))
            return;
        this._boxes.set(box, [
            box.connect('child-added', () => this._queueScan()),
            box.connect('destroy', () => this._boxes.delete(box)),
        ]);
    }

    /** Put the effect on every icon bin under `actor`, or update its colors. */
    private _tintWithin(actor: Clutter.Actor, tint: Tint): void {
        const bin = (actor as IconLike)._iconBin;
        if (bin instanceof Clutter.Actor) {
            let effect = bin.get_effect(EFFECT_NAME) as Duotone | null;
            if (!effect) {
                effect = new DuotoneEffect();
                bin.add_effect_with_name(EFFECT_NAME, effect);
                bin.connect('destroy', () => this._bins.delete(bin));
                this._bins.add(bin);
            }
            effect.setTint(tint);
        }
        for (const child of actor.get_children())
            this._tintWithin(child, tint);
    }

    /** Take every effect off and stop watching the dashes. */
    private _clear(): void {
        for (const bin of this._bins)
            bin.remove_effect_by_name(EFFECT_NAME);
        this._bins.clear();
        for (const [box, ids] of this._boxes)
            ids.forEach(id => box.disconnect(id));
        this._boxes.clear();
    }
}

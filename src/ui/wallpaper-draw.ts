// Draws the wallpaper selector's previews with cairo.

import type {Slot} from '../core/menu/carousel.js';

/** The parts of a cairo context this uses. */
export interface DrawContext<Surface> {
    save(): void;
    restore(): void;
    newPath(): void;
    moveTo(x: number, y: number): void;
    lineTo(x: number, y: number): void;
    closePath(): void;
    clip(): void;
    paint(): void;
    stroke(): void;
    translate(x: number, y: number): void;
    scale(x: number, y: number): void;
    setLineWidth(width: number): void;
    setSourceRGBA(r: number, g: number, b: number, a: number): void;
    setSourceSurface(surface: Surface, x: number, y: number): void;
}

export interface Preview<Surface> {
    /** The image, `center` x `scale` in size; null while it loads. */
    surface: Surface | null;
    /** Shown until the image is there, and for the solid color. */
    color: string;
}

export interface PreviewStyle {
    border: string;
    sliceBorder: string;
    borderWidth: number;
    /** The image size previews are made at, before `scale`. */
    center: {width: number; height: number};
    scale: number;
}

function rgb(hex: string): [number, number, number] {
    const n = parseInt(hex.slice(1, 7), 16);
    return [(n >> 16 & 255) / 255, (n >> 8 & 255) / 255, (n & 255) / 255];
}

function outline<S>(cr: DrawContext<S>, s: Slot): void {
    const half = s.skew / 2;
    cr.newPath();
    cr.moveTo(s.x + half, s.y);
    cr.lineTo(s.x + s.width + half, s.y);
    cr.lineTo(s.x + s.width - half, s.y + s.height);
    cr.lineTo(s.x - half, s.y + s.height);
    cr.closePath();
}

export function drawPreviews<S>(cr: DrawContext<S>, slots: Slot[], selected: number,
    preview: (index: number) => Preview<S>, style: PreviewStyle): void {
    for (const s of slots) {
        const p = preview(s.index);
        const active = s.index === selected;
        cr.save();
        outline(cr, s);
        cr.clip();
        cr.setSourceRGBA(...rgb(p.color), 1);
        cr.paint();
        if (p.surface) {
            // Every slot shows the middle of the same image; the slant's corners
            // reach past its sides, so it is drawn a little larger than the slot.
            const zoom = (style.center.width + s.skew) / style.center.width;
            cr.save();
            cr.translate(s.x + s.width / 2, s.y + s.height / 2);
            cr.scale(zoom / style.scale, zoom / style.scale);
            cr.setSourceSurface(p.surface, -style.center.width * style.scale / 2, -style.center.height * style.scale / 2);
            cr.paint();
            cr.restore();
        }
        if (!active) {
            cr.setSourceRGBA(0, 0, 0, 0.35);
            cr.paint();
        }
        cr.restore();

        outline(cr, s);
        cr.setSourceRGBA(...rgb(active ? style.border : style.sliceBorder), active ? 1 : 0.6);
        cr.setLineWidth(active ? style.borderWidth : 1);
        cr.stroke();
    }
}

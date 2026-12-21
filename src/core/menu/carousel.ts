// Where the wallpaper selector's previews go (pure): one large preview in the
// middle of the monitor, and the others as slanted slices on both sides of it.

/** One preview: a parallelogram whose top edge leans right of its bottom edge. */
export interface Slot {
    index: number;
    /** The left edge at mid-height. */
    x: number;
    y: number;
    width: number;
    height: number;
    /** How far the top edge sits to the right of the bottom one. */
    skew: number;
}

/** The selected preview is at most this much of the monitor. */
const MAX_HEIGHT = 0.62;
const MAX_WIDTH = 0.6;
const ASPECT = 16 / 9;
/** Of the selected preview's height: a slice's height and width, the gap, the slant. */
const SLICE_HEIGHT = 0.91;
const SLICE_WIDTH = 0.17;
const GAP = 0.008;
const SLANT = 0.06;

/** The selected preview's size on a monitor. */
export function centerSize(width: number, height: number): {width: number; height: number} {
    const w = Math.round(Math.min(width * MAX_WIDTH, height * MAX_HEIGHT * ASPECT));
    return {width: w, height: Math.round(w / ASPECT)};
}

/** The previews that show on a monitor, the selected one last so it is drawn on top. */
export function carouselSlots(count: number, selected: number, width: number, height: number): Slot[] {
    if (selected < 0 || selected >= count)
        return [];
    const c = centerSize(width, height);
    const gap = Math.max(2, Math.round(c.height * GAP));
    const sliceHeight = Math.round(c.height * SLICE_HEIGHT);
    const sliceWidth = Math.round(c.height * SLICE_WIDTH);
    const skew = Math.round(sliceHeight * SLANT);
    const left = Math.round((width - c.width) / 2);
    const slice = (index: number, x: number): Slot =>
        ({index, x, y: Math.round((height - sliceHeight) / 2), width: sliceWidth, height: sliceHeight, skew});

    const slots: Slot[] = [];
    let x = left - gap - sliceWidth;
    for (let i = selected - 1; i >= 0 && x + sliceWidth + skew / 2 > 0; i--, x -= sliceWidth + gap)
        slots.push(slice(i, x));
    x = left + c.width + gap;
    for (let i = selected + 1; i < count && x - skew / 2 < width; i++, x += sliceWidth + gap)
        slots.push(slice(i, x));
    slots.push({
        index: selected, x: left, y: Math.round((height - c.height) / 2),
        width: c.width, height: c.height, skew: Math.round(c.height * SLANT),
    });
    return slots;
}

/** The preview under a point, or null. */
export function slotAt(slots: Slot[], x: number, y: number): Slot | null {
    // The last slot is on top.
    for (let i = slots.length - 1; i >= 0; i--) {
        const s = slots[i];
        if (y < s.y || y > s.y + s.height)
            continue;
        const left = s.x + s.skew * (0.5 - (y - s.y) / s.height);
        if (x >= left && x <= left + s.width)
            return s;
    }
    return null;
}

/** One preview left or right, wrapping around at the ends. */
export function stepWrapping(count: number, at: number, delta: number): number {
    return count > 0 ? (((at + delta) % count) + count) % count : 0;
}

/** Several previews left or right, stopping at the ends. */
export function stepClamped(count: number, at: number, delta: number): number {
    return Math.max(0, Math.min(count - 1, at + delta));
}

/** Previews to load, nearest to the selected one first, at most `radius` away. */
export function loadOrder(count: number, selected: number, radius: number): number[] {
    const order: number[] = [];
    if (selected >= 0 && selected < count)
        order.push(selected);
    for (let d = 1; d <= radius; d++) {
        if (selected + d < count)
            order.push(selected + d);
        if (selected - d >= 0)
            order.push(selected - d);
    }
    return order;
}

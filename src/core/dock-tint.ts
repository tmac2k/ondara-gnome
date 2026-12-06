// The two colors the dock's icons are recolored between (pure). Each icon
// pixel's brightness picks a point from `shadow` (dark parts) to `highlight`
// (bright parts), so icons keep their shapes and shading but every one
// comes out in the theme's accent.

import {mix, parseHex, type Palette} from './menu/palette.js';

export interface DockTint {
    shadow: string;
    highlight: string;
}

export function dockTint(p: Palette): DockTint {
    const c = p.colors;
    // The theme's own near-black and near-white, whichever way round it is.
    const dark = p.mode === 'dark' ? c.darker_background : c.foreground;
    const light = p.mode === 'dark' ? c.bright_foreground : c.background;
    return {
        // Dark enough to read as depth, still clearly the accent's hue.
        shadow: mix(dark, c.accent, 0.35),
        // Lifted toward the brightest ink, so white parts of an icon stay
        // bright and the icons stand out from the dock.
        highlight: mix(c.accent, light, 0.45),
    };
}

/** "#rrggbb" as three 0..1 floats, for a shader uniform. */
export function rgbFloats(color: string): [number, number, number] {
    const c = parseHex(color) ?? {r: 0, g: 0, b: 0};
    return [c.r / 255, c.g / 255, c.b / 255];
}

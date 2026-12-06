import {describe, expect, it} from 'vitest';

import {dockTint, rgbFloats} from '../src/core/dock-tint.js';
import {allPalettes, luminance, paletteById} from '../src/core/menu/palette.js';

describe('dockTint', () => {
    it('runs dark to light for every theme, so icons keep their shading', () => {
        for (const p of allPalettes()) {
            const t = dockTint(p);
            expect(luminance(t.highlight), p.id).toBeGreaterThan(luminance(t.shadow));
        }
    });

    it('stays in the accent\'s hue for Night Shift', () => {
        const t = dockTint(paletteById('night-shift')!);
        const [r, g, b] = rgbFloats(t.highlight);
        expect(g).toBeGreaterThan(r);
        expect(b).toBeGreaterThan(r);
    });
});

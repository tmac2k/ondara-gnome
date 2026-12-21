import {describe, expect, it} from 'vitest';

import {carouselSlots, centerSize, loadOrder, slotAt, stepClamped, stepWrapping} from '../src/core/menu/carousel.js';

const SCREENS: [number, number][] = [[1920, 1080], [5120, 2160], [1280, 800], [1080, 1920]];

describe('wallpaper selector layout', () => {
    it('centers the selected preview and draws it last', () => {
        for (const [w, h] of SCREENS) {
            const slots = carouselSlots(12, 5, w, h);
            const center = slots[slots.length - 1];
            expect(center.index).toBe(5);
            expect({width: center.width, height: center.height}).toEqual(centerSize(w, h));
            expect(Math.abs(center.x * 2 + center.width - w)).toBeLessThanOrEqual(1);
            expect(center.height).toBeLessThan(h * 0.65);
            expect(center.width).toBeLessThan(w * 0.65);
        }
    });

    it('keeps slices in order on both sides without overlap', () => {
        const slots = [...carouselSlots(40, 20, 1920, 1080)].sort((a, b) => a.index - b.index);
        expect(slots.length).toBeGreaterThan(5);
        for (let i = 1; i < slots.length; i++) {
            expect(slots[i].index).toBe(slots[i - 1].index + 1);
            expect(slots[i].x).toBeGreaterThan(slots[i - 1].x + slots[i - 1].width);
        }
    });

    it('fills the monitor to its edges when there are enough wallpapers', () => {
        const slots = carouselSlots(200, 100, 5120, 2160);
        expect(Math.min(...slots.map(s => s.x - s.skew / 2))).toBeLessThanOrEqual(0);
        expect(Math.max(...slots.map(s => s.x + s.width + s.skew / 2))).toBeGreaterThanOrEqual(5120);
    });

    it('has nothing to the left of the first or right of the last', () => {
        expect(carouselSlots(3, 0, 1920, 1080).map(s => s.index)).toEqual([1, 2, 0]);
        expect(carouselSlots(1, 0, 1920, 1080)).toHaveLength(1);
        expect(carouselSlots(0, 0, 1920, 1080)).toEqual([]);
        expect(carouselSlots(3, -1, 1920, 1080)).toEqual([]);
    });

    it('finds the preview under the pointer, slant included', () => {
        const slots = carouselSlots(5, 2, 1920, 1080);
        expect(slotAt(slots, 960, 540)?.index).toBe(2);
        const next = slots.find(s => s.index === 3)!;
        expect(slotAt(slots, next.x + next.width / 2, 540)?.index).toBe(3);
        const center = slots[slots.length - 1];
        // Just inside the left edge at mid-height is outside it at the top, and inside at the bottom.
        expect(slotAt([center], center.x + 2, center.y + 1)).toBeNull();
        expect(slotAt([center], center.x + 2, center.y + center.height - 1)?.index).toBe(2);
        expect(slotAt(slots, 960, 5)).toBeNull();
    });
});

describe('wallpaper selector movement', () => {
    it('wraps one at a time and stops at the ends by page', () => {
        expect(stepWrapping(4, 3, 1)).toBe(0);
        expect(stepWrapping(4, 0, -1)).toBe(3);
        expect(stepWrapping(1, 0, 1)).toBe(0);
        expect(stepClamped(4, 1, 5)).toBe(3);
        expect(stepClamped(4, 1, -5)).toBe(0);
        // A theme set to an image that is gone starts at the first.
        expect(stepClamped(4, -1, 0)).toBe(0);
    });

    it('loads the nearest previews first', () => {
        expect(loadOrder(10, 4, 2)).toEqual([4, 5, 3, 6, 2]);
        expect(loadOrder(3, 0, 9)).toEqual([0, 1, 2]);
        expect(loadOrder(0, 0, 9)).toEqual([]);
    });
});

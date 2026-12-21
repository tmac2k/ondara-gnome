// What Ondara reads back from disk about imported themes (pure): theme.json,
// the Omarchy catalog cache and collections.json. Other programs can write
// these files, so nothing in them is taken as it stands.

import {githubRepoUrl} from './github.js';
import {cleanName, plainText} from './menu/palette.js';
import type {RawTheme} from './menu/raw-theme.js';

export const THEME_ID = /^(?:omarchy|custom)-[a-z0-9][a-z0-9-]{0,80}$/;
/** A folder name in basecamp/omarchy's themes/. */
const SLUG = /^[a-z0-9][a-z0-9._-]{0,99}$/;
const MAX_ENTRIES = 2000;
const MAX_VALUES = 200;
const MAX_VALUE_LENGTH = 200;

export interface CatalogEntry {
    id: string;
    name: string;
    /** Official themes: the folder name in basecamp/omarchy's themes/. */
    slug?: string;
    /** Community themes: the GitHub repository. */
    url?: string;
}

export interface OmarchyCatalog {
    fetched: number;
    official: CatalogEntry[];
    community: CatalogEntry[];
    errors: string[];
}

/** What the last custom theme sync installed (~/.local/share/ondara/collections.json). */
export interface CustomCollection {
    url: string;
    name: string;
    themes: string[];
    /** Theme id to the wallpaper files the collection added to it. */
    wallpapers: Record<string, string[]>;
}

function record(value: unknown): Record<string, unknown> | null {
    return value && typeof value === 'object' && !Array.isArray(value) ? value as Record<string, unknown> : null;
}

/** colors.toml-style values: short strings under plain keys. */
function values(value: unknown): Record<string, string> {
    const out: Record<string, string> = {};
    for (const [k, v] of Object.entries(record(value) ?? {}).slice(0, MAX_VALUES)) {
        if (typeof v === 'string' && v.length <= MAX_VALUE_LENGTH && /^[a-z][a-z0-9_]*$/.test(k))
            out[k] = v;
    }
    return out;
}

/** A theme.json in the folder named `id`, or null for one to skip. */
export function importedTheme(id: string, data: unknown): RawTheme | null {
    const d = record(data);
    if (!d || !THEME_ID.test(id) || d.id !== id)
        return null;
    const name = cleanName(d.name);
    return name ? {id, name, values: values(d.values)} : null;
}

function entry(value: unknown): CatalogEntry | null {
    const e = record(value);
    if (!e || typeof e.id !== 'string' || !THEME_ID.test(e.id))
        return null;
    const name = cleanName(e.name);
    if (!name)
        return null;
    const out: CatalogEntry = {id: e.id, name};
    if (typeof e.slug === 'string' && SLUG.test(e.slug))
        out.slug = e.slug;
    // Only a URL in the form githubRepoUrl() writes, so it can't be read as an option.
    if (typeof e.url === 'string' && githubRepoUrl(e.url) === e.url)
        out.url = e.url;
    return out;
}

function entries(value: unknown): CatalogEntry[] {
    if (!Array.isArray(value))
        return [];
    return value.slice(0, MAX_ENTRIES).map(entry).filter((e): e is CatalogEntry => e !== null);
}

/** The catalog cache's content, or null when it isn't one. */
export function omarchyCatalog(data: unknown): OmarchyCatalog | null {
    const d = record(data);
    if (!d)
        return null;
    return {
        fetched: typeof d.fetched === 'number' && Number.isFinite(d.fetched) ? d.fetched : 0,
        official: entries(d.official),
        community: entries(d.community),
        errors: Array.isArray(d.errors)
            ? d.errors.filter((e): e is string => typeof e === 'string').slice(0, 10).map(e => plainText(e)).filter(Boolean)
            : [],
    };
}

/** collections.json's content, or null when nothing is installed. */
export function customCollection(data: unknown): CustomCollection | null {
    const d = record(data);
    if (!d)
        return null;
    const themes = Array.isArray(d.themes)
        ? d.themes.filter((t): t is string => typeof t === 'string' && THEME_ID.test(t)).slice(0, MAX_ENTRIES)
        : [];
    const wallpapers: Record<string, string[]> = {};
    for (const [id, names] of Object.entries(record(d.wallpapers) ?? {}).slice(0, MAX_ENTRIES)) {
        if (Array.isArray(names) && /^[a-z0-9][a-z0-9-]{0,90}$/.test(id))
            wallpapers[id] = names.filter((n): n is string => typeof n === 'string');
    }
    if (themes.length === 0 && Object.values(wallpapers).every(n => n.length === 0))
        return null;
    return {
        url: typeof d.url === 'string' ? d.url.slice(0, 500) : '',
        name: cleanName(d.name, 'Custom themes'),
        themes,
        wallpapers,
    };
}

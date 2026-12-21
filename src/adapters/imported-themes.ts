// Themes imported from Omarchy (app-themes/omarchy.py writes them) or from a
// custom theme collection (app-themes/custom.py), shared by the shell and the
// preferences window (no Shell imports here). Each one is
// ~/.local/share/ondara/themes/<id>/theme.json: {id, name, source, values}.
// The list of themes that can be imported is cached in
// ~/.cache/ondara/omarchy-catalog.json.

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

import {customCollection, importedTheme, omarchyCatalog, THEME_ID, type CustomCollection, type OmarchyCatalog} from '../core/imported.js';
import {setImportedThemes} from '../core/menu/palette.js';
import type {RawTheme} from '../core/menu/raw-theme.js';

export type {CatalogEntry, CustomCollection, OmarchyCatalog} from '../core/imported.js';

const decoder = new TextDecoder();
/** No file read here is anywhere near this size; a larger one is not ours. */
const MAX_JSON = 4 * 1024 * 1024;

export function importedThemesDir(): string {
    return GLib.build_filenamev([GLib.get_user_data_dir(), 'ondara', 'themes']);
}

function readJson(path: string): unknown {
    try {
        const info = Gio.File.new_for_path(path).query_info('standard::size', Gio.FileQueryInfoFlags.NONE, null);
        if (info.get_size() > MAX_JSON)
            return null;
        const [ok, bytes] = GLib.file_get_contents(path);
        return ok ? JSON.parse(decoder.decode(bytes)) : null;
    } catch {
        return null;
    }
}

/** Every imported theme on disk. A broken file is skipped. */
export function readImportedThemes(): RawTheme[] {
    const dir = Gio.File.new_for_path(importedThemesDir());
    const themes: RawTheme[] = [];
    try {
        const e = dir.enumerate_children('standard::name,standard::type', Gio.FileQueryInfoFlags.NONE, null);
        let info: Gio.FileInfo | null;
        while ((info = e.next_file(null)) !== null) {
            const id = info.get_name();
            if (info.get_file_type() !== Gio.FileType.DIRECTORY || !THEME_ID.test(id))
                continue;
            const theme = importedTheme(id, readJson(GLib.build_filenamev([importedThemesDir(), id, 'theme.json'])));
            if (theme)
                themes.push(theme);
        }
        e.close(null);
    } catch {
        // No themes imported yet.
    }
    return themes;
}

/** Re-read the imported themes into the palette list. */
export function loadImportedThemes(): void {
    setImportedThemes(readImportedThemes());
}

export function catalogPath(): string {
    return GLib.build_filenamev([GLib.get_user_cache_dir(), 'ondara', 'omarchy-catalog.json']);
}

/** The cached list of importable themes, or null when it was never fetched. */
export function readCatalog(): OmarchyCatalog | null {
    return omarchyCatalog(readJson(catalogPath()));
}

/** The installed custom theme collection, or null when there is none. */
export function readCollection(): CustomCollection | null {
    return customCollection(readJson(GLib.build_filenamev([GLib.get_user_data_dir(), 'ondara', 'collections.json'])));
}

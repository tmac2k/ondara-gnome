// Fixed workspace count (§5.2). GNOME still owns the workspaces: Ondara only
// flips GNOME's own dynamic-workspaces / num-workspaces settings while enabled,
// and puts back what the user had on disable (crash-safe, like edge tiling).

import Gio from 'gi://Gio';

import type {SettingsAdapter} from './settings.js';

interface Backup {
    dynamic: boolean;
    count: number;
}

export class WorkspacePrefs {
    private _settings: SettingsAdapter;
    private _mutter: Gio.Settings | null = null;
    private _wm: Gio.Settings | null = null;

    constructor(settings: SettingsAdapter) {
        this._settings = settings;
    }

    /** Apply (or undo) the fixed workspace count to match Ondara's settings. */
    sync(): void {
        const cfg = this._settings.config;
        if (!cfg.fixedWorkspaces) {
            this.restore();
            return;
        }
        this._mutter ??= new Gio.Settings({schema_id: 'org.gnome.mutter'});
        this._wm ??= new Gio.Settings({schema_id: 'org.gnome.desktop.wm.preferences'});
        // Save the user's values once, before the first change, so a crash
        // (or a re-enable after one) still restores the originals.
        if (!this._settings.getJson<Backup | null>('workspace-prefs-backup', null)) {
            this._settings.setJson('workspace-prefs-backup', {
                dynamic: this._mutter.get_boolean('dynamic-workspaces'),
                count: this._wm.get_int('num-workspaces'),
            } satisfies Backup);
        }
        if (this._wm.get_int('num-workspaces') !== cfg.workspaceCount)
            this._wm.set_int('num-workspaces', cfg.workspaceCount);
        if (this._mutter.get_boolean('dynamic-workspaces'))
            this._mutter.set_boolean('dynamic-workspaces', false);
    }

    restore(): void {
        const stored = this._settings.getJson<Partial<Backup> | null>('workspace-prefs-backup', null);
        // Only a backup of the right shape is put back; the schema allows 1 to 36 workspaces.
        const backup = stored && typeof stored === 'object' && typeof stored.dynamic === 'boolean' &&
            Number.isInteger(stored.count) && stored.count! >= 1 && stored.count! <= 36 ? stored as Backup : null;
        if (stored && !backup)
            this._settings.setJson('workspace-prefs-backup', null);
        if (backup) {
            this._mutter ??= new Gio.Settings({schema_id: 'org.gnome.mutter'});
            this._wm ??= new Gio.Settings({schema_id: 'org.gnome.desktop.wm.preferences'});
            try {
                this._wm.set_int('num-workspaces', backup.count);
                this._mutter.set_boolean('dynamic-workspaces', backup.dynamic);
            } catch (e) {
                logError(e as Error, '[Ondara] restoring workspace settings');
            }
            this._settings.setJson('workspace-prefs-backup', null);
        }
        this._mutter = null;
        this._wm = null;
    }
}

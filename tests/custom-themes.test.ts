import {execFileSync, spawnSync} from 'node:child_process';
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {afterAll, expect, it} from 'vitest';

// custom.py against a collection in a local git repository: nothing here touches the network.
const root = mkdtempSync(join(tmpdir(), 'ondara-custom-'));
afterAll(() => rmSync(root, {recursive: true, force: true}));
const repo = join(root, 'collection');
const data = join(root, 'data/ondara');
const env = {
    PATH: process.env.PATH ?? '/usr/bin:/bin', HOME: root, GIT_CONFIG_NOSYSTEM: '1',
    XDG_DATA_HOME: join(root, 'data'), XDG_CACHE_HOME: join(root, 'cache'), XDG_STATE_HOME: join(root, 'state'),
};
const PNG = Buffer.from('\x89PNG\r\n\x1a\nimage', 'binary');

function git(...args: string[]): void {
    execFileSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'init.defaultBranch=main', ...args],
        {cwd: repo, env, stdio: 'ignore'});
}

function write(path: string, content: string | Buffer): void {
    mkdirSync(join(repo, path, '..'), {recursive: true});
    writeFileSync(join(repo, path), content);
}

function commit(manifest: unknown): void {
    write('ondara-themes.json', JSON.stringify(manifest));
    git('add', '-A');
    git('commit', '-qm', 'update');
}

function custom(...args: string[]): {status: number | null; out: Record<string, unknown>; stderr: string} {
    const r = spawnSync('python3', ['-I', 'app-themes/custom.py', ...args], {env, encoding: 'utf8'});
    const last = r.stdout.trim().split('\n').pop();
    return {status: r.status, out: last ? JSON.parse(last) : {}, stderr: r.stderr};
}

const has = (path: string) => existsSync(join(data, path));

it('takes only URLs git can be given safely, never one with credentials', () => {
    const check = (url: string) => spawnSync('python3', ['-I', '-c',
        `import sys; sys.path.insert(0, "app-themes")\nimport custom\ncustom.check_url(${JSON.stringify(url)})`], {env}).status;
    for (const url of ['git@github.com:you/themes.git', 'https://github.com/you/themes.git', 'ssh://git@host:22/x.git', 'file:///srv/themes'])
        expect(check(url)).toBe(0);
    for (const url of ['', '--upload-pack=x', 'ext::sh -c x', 'https://user:token@github.com/a/b', 'https://token@github.com/a/b',
        'http://github.com/a/b', 'file://host/x', 'git@github.com:a b', 'ssh://-oProxyCommand=x/y', 'ssh://-x@host/y',
        'git@-host:a/b', 'https://-host/a/b'])
        expect(check(url)).not.toBe(0);
});

it('installs new themes, adds wallpapers to existing ones, and skips what it must not read', () => {
    mkdirSync(repo, {recursive: true});
    git('init', '-q');
    write('themes/harbor-night/colors.toml', 'background = "#101010"\nforeground = "#eeeeee"\naccent = "#7aa2f7"\nname = "x"\n');
    write('themes/harbor-night/light.mode', '');
    write('themes/harbor-night/backgrounds/1-harbor.png', PNG);
    write('themes/harbor-night/backgrounds/fake.png', '<svg/>');
    write('themes/haze-extra/backgrounds/extra-a.png', PNG);
    write('themes/haze-extra/backgrounds/extra-b.png', PNG);
    write('themes/haze-extra/backgrounds/clash.png', PNG);
    write('themes/haze-extra/colors.toml', 'background = "#000000"\nforeground = "#ffffff"\n');
    write('themes/nowhere/backgrounds/n.png', PNG);
    write('secret.png', PNG);
    symlinkSync('../../../secret.png', join(repo, 'themes/haze-extra/backgrounds/link.png'));
    commit({
        version: 1,
        name: 'Test collection',
        themes: [
            {path: 'themes/harbor-night'},
            {extends: 'haze', path: 'themes/haze-extra'},
            {extends: 'not-a-theme', path: 'themes/nowhere'},
            {path: 'themes/../secret'},
        ],
        omarchy: [{url: 'https://example.com/not/github'}],
    });
    // A wallpaper of the user's with a name the collection also uses.
    mkdirSync(join(data, 'backgrounds/haze'), {recursive: true});
    writeFileSync(join(data, 'backgrounds/haze/clash.png'), 'mine');

    const r = custom('sync', `file://${repo}`);
    expect(r.status).toBe(0);
    expect(r.out.imported).toEqual(['custom-harbor-night']);
    expect(r.out.wallpapers).toBe(3);
    expect((r.out.failed as {name: string}[]).map(f => f.name)).toEqual(['themes/../secret', 'themes/nowhere', 'https://example.com/not/github']);

    const theme = JSON.parse(readFileSync(join(data, 'themes/custom-harbor-night/theme.json'), 'utf8'));
    expect(theme).toMatchObject({id: 'custom-harbor-night', name: 'Harbor Night', source: `file://${repo}`,
        values: {background: '#101010', foreground: '#eeeeee', accent: '#7aa2f7', mode: 'light'}});
    expect(has('backgrounds/custom-harbor-night/1-harbor.png')).toBe(true);
    expect(has('backgrounds/custom-harbor-night/fake.png')).toBe(false);
    expect(has('backgrounds/haze/extra-a.png') && has('backgrounds/haze/extra-b.png')).toBe(true);
    expect(has('backgrounds/haze/link.png') || has('themes/custom-haze-extra')).toBe(false);
    expect(readFileSync(join(data, 'backgrounds/haze/clash.png'), 'utf8')).toBe('mine');
    expect(JSON.parse(readFileSync(join(data, 'collections.json'), 'utf8'))).toMatchObject({
        url: `file://${repo}`, name: 'Test collection', themes: ['custom-harbor-night'],
        wallpapers: {'custom-harbor-night': ['1-harbor.png'], haze: ['extra-a.png', 'extra-b.png']},
    });
});

it('a later sync, with no URL, removes only what it added and is no longer listed', () => {
    rmSync(join(repo, 'themes/haze-extra/backgrounds/extra-b.png'));
    commit({version: 1, themes: [{extends: 'haze', path: 'themes/haze-extra'}]});
    writeFileSync(join(data, 'backgrounds/haze/mine.png'), PNG);

    const r = custom('sync');
    expect(r.status).toBe(0);
    expect(r.out).toMatchObject({removed: ['custom-harbor-night'], removed_wallpapers: 1, wallpapers: 0});
    expect(has('themes/custom-harbor-night') || has('backgrounds/custom-harbor-night')).toBe(false);
    expect(has('backgrounds/haze/extra-a.png')).toBe(true);
    expect(has('backgrounds/haze/extra-b.png')).toBe(false);
    expect(has('backgrounds/haze/mine.png') && has('backgrounds/haze/clash.png')).toBe(true);
});

it('refuses a bad manifest without changing anything, and remove takes everything it added', () => {
    commit({version: 2});
    const bad = custom('sync');
    expect(bad.status).toBe(1);
    expect(bad.stderr).toContain('version must be 1');
    expect(has('backgrounds/haze/extra-a.png')).toBe(true);

    expect(custom('remove').out).toEqual({removed: [], removed_wallpapers: 1});
    expect(has('backgrounds/haze/extra-a.png') || has('collections.json')).toBe(false);
    expect(has('backgrounds/haze/mine.png') && has('backgrounds/haze/clash.png')).toBe(true);
});

it('reports a repository it cannot fetch', () => {
    const r = custom('sync', `file://${root}/missing`);
    expect(r.status).toBe(1);
    expect(r.stderr).toMatch(/Custom themes: .*missing/);
});

it('keeps a theme name to one line with no slashes, whatever the manifest says', () => {
    commit({version: 1, name: 'A\ncollection', themes: [{path: 'themes/harbor-night', name: 'Bad\nname/../x "q"\u0007\u2028end'}]});
    const r = custom('sync', `file://${repo}`);
    expect(r.status).toBe(0);
    expect(r.out.name).toBe('A collection');
    const theme = JSON.parse(readFileSync(join(data, 'themes/custom-harbor-night/theme.json'), 'utf8'));
    expect(theme.name).toBe('Bad name .. x "q" end');
    expect(custom('remove').status).toBe(0);
});

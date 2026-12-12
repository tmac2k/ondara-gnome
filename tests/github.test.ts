import {describe, expect, it} from 'vitest';

import {collectionRepoUrl, githubRepoUrl, repoLabel} from '../src/core/github.js';

describe('githubRepoUrl', () => {
    it('takes the forms people paste', () => {
        for (const text of [
            'https://github.com/owner/omarchy-x-theme',
            '  https://github.com/owner/omarchy-x-theme/  ',
            'http://www.github.com/owner/omarchy-x-theme.git',
            'github.com/owner/omarchy-x-theme',
            'git@github.com:owner/omarchy-x-theme.git',
            'https://github.com/owner/omarchy-x-theme/tree/main/backgrounds',
            'https://github.com/owner/omarchy-x-theme?tab=readme-ov-file#install',
        ])
            expect(githubRepoUrl(text)).toBe('https://github.com/owner/omarchy-x-theme');
    });

    it('refuses anything else', () => {
        for (const text of ['', 'tokyo night', 'https://github.com/owner', 'https://gitlab.com/a/b',
            'https://github.com/../b', 'https://github.com/a b/c', 'https://evil.com/github.com/a/b'])
            expect(githubRepoUrl(text)).toBeNull();
    });

    it('labels a repository by owner and name', () => {
        expect(repoLabel('https://github.com/owner/repo')).toBe('owner/repo');
    });
});

describe('collectionRepoUrl', () => {
    it('takes the clone URLs git understands', () => {
        for (const url of ['git@github.com:you/themes.git', 'https://github.com/you/themes', 'ssh://git@host:2222/you/themes.git', 'file:///srv/themes'])
            expect(collectionRepoUrl(`  ${url} `)).toBe(url);
    });

    it('refuses credentials in the URL and anything git could take as an option', () => {
        for (const text of ['', 'themes', '-uhttps://x', 'ext::sh -c x', 'https://user:token@github.com/a/b',
            'https://token@github.com/a/b', 'http://github.com/a/b', 'git@github.com:a b'])
            expect(collectionRepoUrl(text)).toBeNull();
    });
});

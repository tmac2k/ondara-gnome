// GitHub repository URLs, as people paste them (pure).

const NAME = /^[A-Za-z0-9_.-]+$/;

/**
 * The repository a pasted GitHub link points at, as "https://github.com/<owner>/<repo>",
 * or null when it isn't one. Takes the forms people copy: with or without the
 * scheme or "www.", a ".git" clone URL, an SSH clone URL, or a link to a
 * branch, folder or file inside the repository.
 */
export function githubRepoUrl(text: string): string | null {
    let s = text.trim();
    const ssh = /^git@github\.com:(.+)$/i.exec(s);
    if (ssh) {
        s = ssh[1];
    } else {
        const m = /^(?:https?:\/\/)?(?:www\.)?github\.com\/(.+)$/i.exec(s);
        if (!m)
            return null;
        s = m[1];
    }
    s = s.replace(/[?#].*$/, '');
    const [owner, rawRepo] = s.split('/');
    const repo = rawRepo?.replace(/\.git$/i, '');
    if (!owner || !repo || !NAME.test(owner) || !NAME.test(repo) || /^\.+$/.test(owner) || /^\.+$/.test(repo))
        return null;
    return `https://github.com/${owner}/${repo}`;
}

/** "owner/repo" for a URL from githubRepoUrl(). */
export function repoLabel(url: string): string {
    return url.replace(/^https:\/\/github\.com\//, '');
}

/**
 * A custom themes repository as typed in the preferences, trimmed, or null when
 * git can't be given it safely: https:// (without credentials in it), ssh://,
 * git@host:path or file:///path. app-themes/custom.py checks the same way.
 */
export function collectionRepoUrl(text: string): string | null {
    const s = text.trim();
    if (!s || s.startsWith('-') || /[\s\x00-\x1f]/.test(s))
        return null;
    if (/^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+:[A-Za-z0-9._~/-]+$/.test(s))
        return s;
    const m = /^(https|ssh):\/\/(?:([^/@]*)@)?([A-Za-z0-9.-]+)(?::\d+)?(\/.*)?$/.exec(s);
    if (m) {
        // A token in an https URL would end up in git's argv and logs.
        if (m[1] === 'https' && m[2] !== undefined)
            return null;
        if (m[1] === 'ssh' && m[2]?.includes(':'))
            return null;
        return s;
    }
    return /^file:\/\/\/./.test(s) ? s : null;
}

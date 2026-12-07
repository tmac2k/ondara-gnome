#!/usr/bin/env bash
# Commits the theme defaults picked in tools/theme-defaults/server.py and
# carries them into ondara-gnome. Two steps, so you can look before anything
# leaves the machine:
#
#   release.sh commit [X.Y.Z] [-m "subject"]
#       In themes/ (ondara-themes): checks the themes, bumps VERSION (next
#       patch unless X.Y.Z is given), commits the colors.toml changes on main
#       and tags vX.Y.Z. Local only.
#
#   release.sh publish [--yes]
#       Pushes themes/ main and the tag to GitHub (asks first unless --yes),
#       pins ondara-gnome to it with scripts/pin-themes.sh, runs the tests and
#       commits "Take ondara-themes X.Y.Z: ..." in ondara-gnome. Not pushed.
#
#   release.sh undo
#       Drops an unpublished `commit`: deletes the tag and resets main back
#       one commit, keeping your colors.toml edits in the working tree.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
themes="$root/themes"
cd "$root"

die() { echo "release: $*" >&2; exit 1; }
tg() { git -C "$themes" "$@"; }

[[ -d "$themes/themes" ]] || die "no themes/ submodule. Run: git submodule update --init themes"

theme_name() { sed -n 's/^name *= *"\(.*\)"/\1/p' "$themes/themes/$1/colors.toml"; }

# "Fjord", "Fjord and Dracula", "Fjord, Dracula and Ukiyo", or "five themes".
join_names() {
    local n=$# words=(zero one two three four five six seven eight nine ten)
    if (( n > 4 )); then
        (( n <= 10 )) && echo "${words[$n]} themes" || echo "$n themes"
    elif (( n == 1 )); then echo "$1"
    else
        local out="" i=0
        for name; do
            i=$((i + 1))
            if (( i == 1 )); then out="$name"
            elif (( i == n )); then out+=" and $name"
            else out+=", $name"
            fi
        done
        echo "$out"
    fi
}

cmd_commit() {
    local version="" subject=""
    while (( $# )); do
        case "$1" in
            -m) subject="${2:?-m needs a subject}"; shift 2 ;;
            *) version="${1#v}"; shift ;;
        esac
    done

    local changes others
    changes="$(tg status --porcelain -- 'themes/*/colors.toml')"
    others="$(tg status --porcelain | grep -v -E '^.. themes/[^/]+/colors\.toml$' || true)"
    [[ -n "$changes" ]] || die "no colors.toml changes in themes/. Pick some with tools/theme-defaults/server.py"
    [[ -z "$others" ]] || die "themes/ has other changes; commit or stash them first:
$others"

    python3 "$themes/tools/check.py" || die "themes/tools/check.py failed"

    # The submodule sits detached at the pinned tag, which may be behind
    # GitHub. Commit on main at GitHub's tip, carrying the edits over (git
    # refuses, changing nothing, if a newer commit touched the same files).
    tg fetch -q origin main || die "couldn't fetch ondara-themes from $(tg remote get-url origin)"
    local main
    main="$(tg rev-parse -q --verify refs/heads/main || true)"
    if [[ -n "$main" ]] && ! tg merge-base --is-ancestor "$main" origin/main; then
        die "themes/ main has commits that aren't on GitHub; push or drop them first"
    fi
    tg checkout -q -B main origin/main || die "your edits clash with newer commits on GitHub's main"

    local old
    old="$(tr -d '[:space:]' <"$themes/VERSION")"
    if [[ -z "$version" ]]; then
        IFS=. read -r ma mi pa <<<"$old"
        version="$ma.$mi.$((pa + 1))"
    fi
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must be X.Y.Z, not $version"
    ! tg rev-parse -q --verify "refs/tags/v$version" >/dev/null || die "tag v$version already exists"

    local names=() ids=()
    while read -r path; do
        local id="${path#themes/}"; id="${id%/colors.toml}"
        ids+=("$id"); names+=("$(theme_name "$id")")
    done < <(tg diff --name-only HEAD -- 'themes/*/colors.toml')
    [[ -n "$subject" ]] || subject="Start $(join_names "${names[@]}") on a different wallpaper"

    echo "$version" >"$themes/VERSION"
    tg add VERSION -- 'themes/*/colors.toml'
    local body=""
    for id in "${ids[@]}"; do
        local before after
        before="$(tg show "HEAD:themes/$id/colors.toml" | sed -n 's/^wallpaper *= *"\(.*\)"/\1/p')"
        after="$(sed -n 's/^wallpaper *= *"\(.*\)"/\1/p' "$themes/themes/$id/colors.toml")"
        body+="- $id: ${before:-(first by name)} -> ${after:-(first by name)}"$'\n'
    done
    tg commit -q -m "$subject, and release $version" -m "$body"
    tg tag "v$version"

    echo
    tg log -1 --stat --format='%h %s%n%n%b' | sed 's/^/  /'
    echo "Committed and tagged ondara-themes v$version (local only)."
    echo "Next: tools/theme-defaults/release.sh publish   (or: release.sh undo)"
}

cmd_publish() {
    local yes=""
    [[ "${1:-}" == --yes ]] && yes=1
    local version subject
    version="$(tr -d '[:space:]' <"$themes/VERSION")"
    [[ "$(tg rev-parse -q --verify "refs/tags/v$version^{commit}" || true)" == "$(tg rev-parse HEAD)" ]] \
        || die "themes/ HEAD isn't tagged v$version; run release.sh commit first"
    [[ -z "$(tg status --porcelain)" ]] || die "themes/ has uncommitted changes"
    [[ -z "$(git status --porcelain -- themes.lock)" ]] || die "themes.lock has uncommitted changes"
    subject="$(tg log -1 --format=%s)"

    echo "About to push ondara-themes main and v$version to $(tg remote get-url origin):"
    echo "  $subject"
    if [[ -z "$yes" ]]; then
        read -r -p "Push? [y/N] " answer
        [[ "$answer" == [yY]* ]] || die "not pushed"
    fi
    tg push --atomic origin main "v$version"

    "$root/scripts/pin-themes.sh" "$version"

    if [[ -d "$root/node_modules" ]]; then
        npm --prefix "$root" test --silent || die "tests failed; themes and themes.lock are staged but not committed"
    else
        node "$root/scripts/gen-themes.mjs"
    fi

    # "Start Fjord on a different wallpaper, and release 0.7.1" -> "Take ondara-themes 0.7.1: start Fjord on ..."
    local what="${subject%, and release $version}"
    git commit -q -m "Take ondara-themes $version: ${what,}" -- themes themes.lock
    git log -1 --stat --format='%h %s' | sed 's/^/  /'
    echo "Committed in ondara-gnome (not pushed). Push when ready: git push"
}

cmd_undo() {
    local version
    version="$(tr -d '[:space:]' <"$themes/VERSION")"
    [[ "$(tg rev-parse -q --verify "refs/tags/v$version^{commit}" || true)" == "$(tg rev-parse HEAD)" ]] \
        || die "themes/ HEAD isn't an unpublished v$version release commit"
    if tg ls-remote --exit-code --tags origin "refs/tags/v$version" >/dev/null 2>&1; then
        die "v$version is already on GitHub; undo would rewrite a published release"
    fi
    tg tag -d "v$version" >/dev/null
    tg reset -q --soft HEAD~1
    tg restore -q --staged .
    tg checkout -q HEAD -- VERSION
    echo "Dropped v$version; your colors.toml edits are back in the working tree."
}

case "${1:-}" in
    commit) shift; cmd_commit "$@" ;;
    publish) shift; cmd_publish "$@" ;;
    undo) shift; cmd_undo "$@" ;;
    *) sed -n '2,20s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac

#!/usr/bin/env bash
# Stand-in for pgrep and pkill inside scripts/screenshots.sh (linked under both
# names). It only sees processes started in the screenshot session, the ones
# whose environment carries its ONDARA_SCREENSHOT_SESSION marker, so the
# app-theme helper's reload signals never reach your own Ghostty or btop.
set -uo pipefail
name=$(basename "$0")
marker="ONDARA_SCREENSHOT_SESSION=${ONDARA_SCREENSHOT_SESSION:?}"
real=$(PATH="${PATH#*:}" command -v pgrep)  # skip our own folder, first on PATH

args=("$@")
signal="-TERM"
if [ "$name" = pkill ] && [[ "${args[0]:-}" == -[A-Z0-9]* ]]; then
    signal="${args[0]}"
    args=("${args[@]:1}")
fi

found=1
for pid in $("$real" "${args[@]}"); do
    [ "$pid" = $$ ] || [ "$pid" = "$PPID" ] && continue  # not ourselves, nor who asked
    tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null | grep -qxF "$marker" || continue
    found=0
    if [ "$name" = pkill ]; then kill "$signal" "$pid"; else echo "$pid"; fi
done
exit "$found"

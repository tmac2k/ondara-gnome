# Product brief: double-click the top bar to change its background

Status: draft. Research date: 2026-12-06.

## 1. What Omarchy does

In Omarchy (4.x "Quattro"), double-left-clicking an empty part of the top bar changes how the bar's background looks. Omarchy 4.0 had a two-state toggle (opaque and clear). Release 4.5 (stable Nov 5, 2026) made it a three-state cycle:

**Clear → Glassy → Opaque → Clear**

| State | Look | Detail |
|---|---|---|
| Clear (`none`) | No fill; wallpaper shows through | Text color adapts for legibility. Known weakness: dim inactive items on bright wallpapers (Omarchy issue #14732). |
| Glassy | See-through, blurred | Theme background at alpha 0.35, or the theme's own alpha if lower. Hyprland blur applied through a bar layer rule. |
| Opaque (default) | Solid theme background | |

- **Trigger:** double-left-click on empty bar space (the area you'd drag, between the workspace numbers and the clock). Clicks on widgets are not supposed to trigger it. The fix for widget clicks is Omarchy PR #14649, and I could not confirm it merged.
- **Other entry points:** the menu (Appearance > Menu Bar > Bar Background) and the CLI (`omarchy bar background opaque|glassy|none|cycle`). With no argument the CLI prints the current value. The old `omarchy bar transparent` command is kept for compatibility.
- **Persistence:** stored as `bar.background` in `~/.config/omarchy/shell.json`. It survives theme changes.
- **Related feature:** the same release added Opaque, Transparent and Glassy modes for windows, which share one blur config.

### Omarchy's rough edges worth learning from
- Double-clicking a layout icon changed the workspace layout and the bar look together.
- Clear mode is hard to read on bright wallpapers.
- Blur costs battery, and it may not be applied everywhere (blur rule races, terminals opened earlier).
- Nothing tells you which state you are in while you cycle. The cycle is also blind: you can't jump straight to a state without the menu or CLI.

### Source confidence
- **Solid:** the cycle order, the empty-space trigger, the CLI and menu paths, alpha 0.35, and persistence in `shell.json`. These come from the Omarchy manual, PR #14991 and third-party guides.
- **Not found in any source I read:** DHH's tweet says the bar "picks either dark or light color depending on the background". No page I read describes how it decides. Treat that as unverified.
- The research agent noted that Omarchy 4's bar is QML (`Bar.qml`), not Waybar. That is why Waybar-based guides don't apply.

## 2. Why it matters for Ondara

Ondara keeps GNOME's top bar (SPEC §1 non-goals: no bar replacement), but it already restyles it. `src/ui/panel-style.ts` gives light themes a light bar, and the workspace buttons live in it. The roadmap already includes dock transparency, and `dock-tint` work is in progress. A bar background control fits the same "make GNOME feel like a themed tiling desktop" goal.

## 3. Proposal

Add a **bar background** setting to Ondara with three states that mirror Omarchy: **Clear, Glassy, Opaque**. Opaque is the default, so nothing changes for existing users.

### User-facing behavior
- **Double-click empty bar space** cycles Clear → Glassy → Opaque.
- Also settable from the Super Menu and from prefs, where the user can pick a state directly.
- The choice persists in GSettings (new key, for example `bar-background`, enum `opaque | glassy | clear`).
- Colors come from the active Ondara theme palette (same source `panel-style.ts` uses today).
- Text and icon color follow the background. If the bar is Clear or Glassy, pick light or dark ink from the luminance of the bar's backdrop (or the theme mode). This is the open question that the Omarchy sources didn't answer.
- The overview and lock screen keep GNOME's own bar, as today.

### Goals
- Make the cycle reachable and discoverable in under a second.
- Leave existing behavior unchanged until the user opts in.
- Keep text legible in every state.

### Non-goals
- Replacing the bar or adding widgets.
- Per-widget styling, or bar position changes.
- Blurring app windows. That belongs to a separate window-transparency feature.

## 4. Feasibility on GNOME Shell

| Piece | Approach | Risk |
|---|---|---|
| Double-click detection | Connect to the panel actor's `button-press-event` and check `click_count == 2` with button 1. Ignore events whose source is a panel button (workspace numbers, clock, quick settings). That avoids Omarchy's widget-click bug from day one. | Low |
| Clear / Opaque fill | Toggle a style class on `Main.panel` and extend `panelCss` in `popup-css.js` with the palette color at the chosen alpha. | Low |
| Glassy blur | Add a `Shell.BlurEffect` to a background actor behind the panel. The effect works in the shell, but behaves differently on Wayland and X11, and with the overview. | Medium. Needs a prototype before committing. |
| Legible text in Clear | Compute ink color from the theme mode, or sample the wallpaper. Sampling is costlier and not clearly worth it. | Medium |
| Persistence | New GSettings key and a prefs row (mirrors the dock transparency settings). | Low |
| Teardown | Disconnect signals and remove the class and effect on `disable()`. Follow the same pattern as `PanelStyle`. | Low |

## 5. Open questions
1. **Blur:** is Glassy worth shipping in v1, or do Clear and Opaque ship first? Recommendation: ship those two plus a prototype of Glassy, and decide once blur behaves.
2. **Ink color in Clear:** theme-mode-based (simple, predictable) or wallpaper-sampled (adaptive, more work)? Recommendation: theme-mode first.
3. **Gesture collision:** does any GNOME or extension behavior already use a double-click on the panel (for example maximize-on-title-bar extensions)? Test on GNOME Shell 49/50.
4. **Feedback:** show a brief toast or OSD with the new state name on each double-click, so the blind cycle isn't a mystery.
5. **Accidental triggers:** is double-click too easy to hit by accident? Consider an opt-out toggle in prefs.

## 6. Success criteria
- Double-clicking empty bar space cycles the three states with no flash or relayout.
- Clicking the clock, quick settings and workspace buttons never changes the bar.
- All three states are legible on a dark and a light theme, on a bright wallpaper and a dark one.
- Disabling the extension restores GNOME's stock bar exactly.
- No measurable CPU or GPU cost in Opaque and Clear.

## Sources
- [PR #14991: window transparency and Glassy bar background](https://github.com/omacom/omarchy/pull/14991)
- [Omarchy manual: The Top Bar](https://omarchy.org/manual/the-top-bar/)
- [Starry Hope: Omarchy glassy windows and bar background](https://www.starryhope.com/linux/omarchy-glassy-windows/)
- [DHH on X, Quattro announcement](https://x.com/dhh/status/2080483819166339375) (only the search snippet was read, not the page)

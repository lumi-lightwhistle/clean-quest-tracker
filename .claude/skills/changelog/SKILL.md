---
name: changelog
description: Write the pull request title, and the extra changelog lines in its description, that become Clean Quest Tracker's changelog for players. Use when preparing a pull request or a release, or when the user asks for a changelog or release notes.
---

# Changelog

Players read this, not developers. They want to know what is different when they open the game.

## How the project's changelog works

`tools/release.py` writes it from the pull requests merged since the last release (`docs/RELEASING.md`). Nobody edits `CHANGELOG.md`. What can be controlled is the pull request's title and the `- feat: ...` lines in its description.

| Prefix | Section |
|---|---|
| `feat:` | ✨ New |
| `fix:` | 🐛 Fixed |
| `perf:` | ⚡ Faster |
| `refactor:` `docs:` `chore:` `ci:` `test:` | none: not for players, and no release by themselves |

## The style

1. **One headline per change, written as an overview.** Say what a player gets, in plain words. "Search box redesigned to sit on the bar with a single glowing line", not "added LINE_STOPS and PaintLine".
2. **Group related work under one headline.** Five commits that all touch the quest icons are one line about quest icons, not five.
3. **Say what changed for existing players.** Anything that alters how their current setup looks or behaves gets named, even if small: a setting that moved, a default that changed.
4. **Name settings the way the settings window does** (page, then setting), so players can find them.
5. **Leave out** internal refactors, tool changes, file moves and test notes.
6. No marketing words, no version history, no apologies. Short sentences, active voice.
7. **Start with a capital letter**, after the prefix: `feat: Search box sits on the Quests bar`.

## Steps

1. Read what changed: `git diff origin/main --stat`, then the diff of anything that touches settings, defaults, presets or migrations, since those are the changes players notice.
2. Sort every change into New, Fixed, Faster or not for players, and merge related changes into one headline each.
3. Write the title: the most important headline. Any other headline goes in the description, one per line, starting `- feat: `, `- fix: ` or `- perf: `. The title and those lines each become their own changelog line.
4. Check how it will read (nothing is written):

   ```powershell
   python tools/release.py --pr-title "feat: First headline" --pr-body "- fix: Second headline"
   ```

5. Show the user the result and ask them to confirm the wording. Do not commit, push or release.

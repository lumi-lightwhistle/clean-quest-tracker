# Contributing

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

## Layout

The repository root is the add-on folder. `CleanQuestTracker.toc` lists the load order.

| Folder | What's in it |
|---|---|
| `Core/` | Settings, defaults, presets, migrations, themes, backgrounds and events |
| `Tracker/` | The quest list and its parts: zones, pools, quest items, motion, search, progress bars and party detection |
| `UI/` | The tracker frame (with its backgrounds, effects and borders), the search box, controller navigation and the settings window |
| `Media/` | Textures |
| `tools/` | Dev scripts (not shipped) |
| `tests/` | Offline regression tests, run in CI (not shipped) |
| `Dev/` | `CleanQuestTracker_Tests`, an in-game self-test add-on for developers (not shipped) |
| `docs/` | The README's films (`readme/`), the CurseForge page text, what was chosen and why (`decisions/`), and notes for contributors (not shipped) |

A new Lua or XML file must be listed in the `.toc` with its folder, for example `Tracker\TrackerZones.lua`. CI fails if a file is missing from the `.toc` or the `.toc` lists one that doesn't exist.

## Trying a change in game

Nothing here can run the game, so test in WoW.

```powershell
python tools/sync_game.py --game "C:\path\to\World of Warcraft\_forever_\Interface\AddOns" --all
```

That copies what differs into the add-on's folder there and says whether the game needs `/reload` or a restart. Leave out `--all` to see the differences first, or name files with `--apply` to copy only those. Point it at a test install if you want your live copy left alone.

No Python? Every pull request's `zip` check has the finished add-on to download.

## Before you open a pull request

- Run `python tools/prereview.py`. It is what CI runs: Lua errors, unknown globals, load order, settings nothing reads, stale wording and the offline tests. It needs Python 3.11 or newer and `pip install lupa` (Lua 5.1).
- [`docs/testing.md`](../docs/testing.md) says which changes also need a new test and an in-game `/cqttest` run, and has the manual checklist.
- If you use Claude Code, the skills in `.claude/skills/` do the rest: `pre-commit-review` runs independent reviewer agents over your change before you commit, and `changelog` drafts the pull request title and release notes. A hook (`tools/commit_gate.py`, on the Bash and PowerShell tools) stops `git commit` while the mechanical checks fail.
- Never modify Blizzard's own objective tracker (its methods, pools or templates). It causes taint errors. The add-on draws its own list and hides Blizzard's with a secure state driver.
- With the game's gamepad interface on, never open Blizzard's menus, dialogs, map or chat from add-on code: it blocks the gamepad interface. Use `F.OpenMenu`, `F.Confirm`, `T.ShowOnMap` and `T.LinkQuest` (see `docs/agents/quirks.md`).
- Quest item buttons are secure: do not move layout while they are on screen in combat.
- Say in the pull request how you tested it in game.

## Pull request titles

Use [Conventional Commits](https://www.conventionalcommits.org/): `feat: ...`, `fix: ...`, `perf: ...`, `refactor: ...`, `docs: ...`, `chore: ...`, `ci: ...`, `test: ...`. A check enforces it. Pull requests are squash-merged, and the title becomes the line in the changelog, so write it for players: `fix: party count wrong after /reload`.

## How releases work

Merging publishes nothing. When the maintainer presses the Release button, everything merged since the last release goes out: `feat`, `fix` and `perf` titles make the changelog, and the zip goes to CurseForge and GitHub. See [`docs/RELEASING.md`](../docs/RELEASING.md).

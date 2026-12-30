# Clean Quest Tracker: agent rules

A quest tracker add-on for **WoW Forever** (interface 16001, retail-style UI, Classic-era content). Plain Lua, no build
step, no way to run the game from here. Published on CurseForge (project 1814563). Humans: `.github/CONTRIBUTING.md`.

Read this whole file; it is short on purpose. Detail lives in `docs/agents/`, open it when the task needs it.

## Workflow (every change, in order)
1. **Branch first.** `git fetch origin`, then `git switch -c <type>/<name> origin/main` (use `git worktree add -b ...`
   if the checkout has uncommitted work). One piece of work per branch and per PR, always from fresh `origin/main`,
   never from the branch you happen to be on. Wrong branch after editing: stop and say so.
2. **Orient cheaply.** `python tools/repomap.py` lists every Lua file and what it is for; with a folder, file or name
   (`python tools/repomap.py Tracker/TrackerZones.lua`, `... PoiRoom`) it gives the lines to open. Read only that slice
   (offset and limit, or grep), never a whole 30 KB file to change ten lines. Skip `docs/readme/` and `Releases/`. Use
   a subagent for wide searches.
3. **Make the change small.** Defaults must match what players have today unless the task is to change them.
   Match the file's style: header comment, `-----` section banners (the map is built from them).
4. **Check.** `python tools/prereview.py`, two seconds: Lua errors, unknown globals, the `.toc`, unread settings,
   highlight keys, stale wording, files the docs name, offline tests. All of it must pass, and CI runs the same. Which
   change also needs a new test or `/cqttest`: `docs/testing.md`. To try a change in game, `python tools/sync_game.py`
   shows what differs from the installed add-on and `--apply PATH ...` copies your files; **make no backup copies, git
   is the backup** (`docs/agents/workflow.md`).
5. **Review, sized to the change** (`pre-commit-review` skill, step 0): small fix = script plus one light reviewer;
   new setting, migration, preset or release = full review.
6. **Ship.** PR title is the changelog line: Conventional Commits, written for players (`changelog` skill). Fill in
   the PR checklist and say what was and wasn't tested in game. PRs are squash-merged once the checks pass. Merging
   publishes nothing: a release is the Release workflow, run only when the user asks, and only after asking them whether the
   messenger should announce anything in it (`docs/RELEASING.md`).
7. **Never commit, push or merge unless the user asks.** Ask before deleting anything.

## Never
- **Touch Blizzard's objective tracker:** no replaced methods, no ObjectiveTrackerManager pools or template cache,
  no `g_questPOIButtonPool`, `CanShowPOIs` or EventRegistry triggers (taint errors through Edit Mode). Use our own
  pools and per-instance overrides; hide the native tracker only with `RegisterStateDriver`.
- **Move layout in combat** while a quest item button is on screen (they are secure); catch up on
  `PLAYER_REGEN_ENABLED`.
- **Show something new on a quest's row without reading it in `Tracker/TrackerWatch.lua` too:** a quest event draws only
  what differs there, so the row wouldn't follow it (`docs/agents/quirks.md`, Redraws).
- **Place, show or colour a texture with the game's own calls when it is painted through `Q.Paint`** (`Core/Paint.lua`): that remembers
  what it said last. Every gradient goes through it too (`docs/agents/quirks.md`).
- **Read a value that may be secret** without `Q.Readable` or `issecretvalue`; wrap risky API calls in `pcall`.
- **Edit** `CHANGELOG.md` (history up to 0.10.4; PR titles make the rest) or the `.toc`'s `Version: dev`.
- **Add a Lua or XML file without listing it in the `.toc`** with its folder (`Tracker\X.lua`). `/reload` loads new files too;
  restart the game only if one is missing.
- **Change what a saved value means without bumping `Q.SCHEMA`** and adding a migration in `Core/Core.lua`.
- **Open Blizzard's menus, dialogs, map or chat from add-on code while `Q.GamepadUI()` is true:** it taints the
  gamepad interface (#57). Go through `F.OpenMenu`, `F.Confirm`, `T.ShowOnMap` and `T.LinkQuest`.
- **Change the gamepad interface's state (its frame manager, `SmartNavigation`) in combat**, or other than through
  the functions Blizzard wraps for add-ons; reading (`GetCurrentButton`) is fine (`docs/agents/quirks.md`, Gamepad UI).

## Shape of the add-on
- Root is the add-on: `CleanQuestTracker.toc`; Lua in `Core/` (settings, presets, migrations, themes, backgrounds, events,
  helpers), `Tracker/` (the quest list and its parts, party badges, progress bars), `UI/` (frame, search box,
  controller navigation, settings window); textures in `Media/`. Files share state through namespaces on the add-on
  table: `Q`, `Q.Tracker` (T), `F`, `P`, `O`. Settings live in `Q.db`, defaults in `Q.defaults`; each module (Original, Framed,
  the themes) keeps its own of the ones that make up a look, sizes and spacing too, so read those with `Q.Get` and `Q.Color` and save them with `Q.Set` (`Core/Themes.lua`).
- Settings window: `UI/Options.lua` draws it, with the modules along its top (`UI/OptionsShelf.lua`), the tracker at its left
  (`UI/OptionsSample.lua`), the pages' lines (`UI/OptionsRows.lua`) and small pictures (`UI/OptionsPictures.lua`); `UI/OptionsMotion.lua` is how it moves and answers the mouse
  (springs, page turns, presses), and `UI/OptionsGamepad.lua` goes through it with a controller, over all that takes a press there. `UI/OptionsPages.lua` lists what each page holds, and `UI/OptionsSearch.lua` finds settings from
  that list. What is changed there is a draft (`Core/Draft.lua`): only the window's own tracker shows it until the bar at its foot saves it
  (`UI/OptionsSave.lua`). All the window runs is run in the draft, so make its frames with `O.CreateFrame` and wrap other callbacks in
  `O.Own`. Add or move a setting in the pages file (its fields: `docs/agents/settings-pages.md`), with a name that reads on its own; a setting nothing reads fails `prereview.py`.
- Everything else (files, functions, line numbers): `python tools/repomap.py`.

## Open when needed
- `docs/agents/quirks.md`: every known WoW, client, texture, font and Windows quirk, with the reason. Read before
  touching icons, fonts, textures, party detection, redraw timing, menus, dialogs, the map, chat, the gamepad
  interface or shell scripts.
- `docs/agents/workflow.md`: tools, branches and worktrees, trying a change in game, token-saving habits.
- `docs/RELEASING.md`: pull request to players, and what to do when a release fails.
- `docs/rework.md`: the rework under way: its stages, the causes still to fix, what is slow in the game and how to measure it.
- `docs/decisions/<area>.md`: what was picked and why (themes, backgrounds, hover, the settings pages, README). Read before changing a look.
- `docs/testing.md`: the three test layers (offline, `/cqttest`, manual checklist) and which change needs which.

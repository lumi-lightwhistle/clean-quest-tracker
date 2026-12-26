# Workflow, tools and cost

## Tools (`tools/`)
- `prereview.py`: every check that needs no game, in one go (its docstring lists them). `--ci` is what CI runs: a check
  that can't run is then a failure and not a skip.
- `check_lua.py`: compiles the Lua with Lua 5.1 and reports global names that aren't in `globals.txt`: a typo, a missing
  `local`, or a new game function to add there.
- `repomap.py`: the map of the Lua, printed from the files as they are now. No arguments: every file. A folder or file:
  its sections and functions with their lines. A name: where it is defined and used.
- `sync_game.py`: what differs between this checkout and the installed add-on; `--apply PATH ...` copies those files,
  `--all` everything.
- `release.py`, `zipcheck.py`: the next version and changelog, and the check of the zip (`docs/RELEASING.md`).
- `runtests.py`: only the offline tests (`tests/run.lua`), with Lua 5.1 or the `lupa` package; exit 77 without either.
- `commit_gate.py`: Claude Code hook that blocks `git commit` while `prereview.py` fails. Needs `python` on the path.
- `zone_names.py`: rebuilds `Core/ZoneNames.lua` from the game's data; the daily Zone names workflow runs it.
- `measure/run.py`: what each thing the tracker does asks of the game, counted offline; the size of everything; and the timing kit for the
  running game. How to use them for a before and after: `docs/rework.md`, Measuring again.
- `pictures.py`: how a picture is saved, for the scripts below: a large one compressed (BLP), a small one as an exact TGA.
- `img.py`, `badges.py`, `make_icon.py`, `search_icon.py`, `tick_icon.py`, `poi_icons.py` (quest icon styles' art, and the untracked markers' dot, pill ends and eye; needs numpy and Pillow): image drawing for `Media/` and `docs/`.
- `border.py`: the rounded corners of the border and the background, and a soft glow (`python tools/border.py Media`).
- `theme_art.py`: the shades, light and lines of the themes (`python tools/theme_art.py Media`; needs numpy). The pictures in
  their title bars are the game's own files, not ours.
- `title_bars.py`: what a theme's title bar can have in the place of its picture, frosted glass, silk and two colours (`python tools/title_bars.py Media`;
  needs numpy and Pillow).
- `title_styles.py`: the soft shapes of the titles Original can have (`python tools/title_styles.py Media`; needs numpy).
- `title_icons.py`: the title bar's icons, one picture for each set and module (`python tools/title_icons.py Media`; needs numpy and Pillow),
  from the lossless sheets in `tools/art-src/title-icons`. Its docstring has their places; `F.DrawTitleIcon` in `UI/Frame.lua` counts on them.
- `effects_art.py`: the pictures of the themes' effects (`python tools/effects_art.py Media [name ...]`; needs numpy and Pillow), from the
  lossless sources in `tools/art-src/effects`. Its docstring has every picture's size and cells; `UI/FrameEffects.lua` counts on them.
- `stars.py`: the star dust and stars of the night backgrounds (`python tools/stars.py Media`; needs numpy) and their star list.
- `zone_pictures.py`: the pictures of battlegrounds and new dungeons that the game has neither a map nor a painting of (`python tools/zone_pictures.py Media`;
  needs numpy and Pillow), from `tools/art-src/zone-pictures.webp`. `Core/ZoneArt.lua` has them by number.
- `scene.py`: the picture of the game world on the Look page (`python tools/scene.py Media`; needs Pillow), cut from
  `tools/art-src/scene.webp`.
- `backgrounds.py`: the moving backgrounds' pictures and the light behind a hovered quest (`python tools/backgrounds.py
  Media`; needs numpy). A new background is an entry in `Core/Backgrounds.lua`, whose header explains the fields (a new
  direction of scrolling also needs a template in `UI/FrameSky.xml`).

## Branches, checks and merging
- Every change: its own branch off fresh `origin/main` (`git fetch origin` first), its own PR. Forks: the same.
- The checks and how a release is made: `docs/RELEASING.md`.
- **After a merge, clear up.** GitHub deletes the merged branch; the local branch and its worktree stay behind. `git fetch
  --prune`, then `git branch -vv` marks those branches `gone`. When `git status` in the worktree is clean, and with the
  user's OK: `git worktree remove <folder>` and `git branch -D <name>` (squash merges look unmerged to git, so `-d`
  refuses).
- **Then put the main checkout back on `main`**, when `git status` there is clean: `git switch main` and `git pull
  --ff-only`. Sessions start there and read its `AGENTS.md`, so an old branch means old rules. For several pieces of work
  at once, a worktree beside it: `git worktree add -b <type>/<name> ../CQT-<name> origin/main`.

## Tests
- Three layers, and which change needs which: `docs/testing.md`. Offline tests (`tests/`) run in CI and in
  `prereview.py`; `/cqttest` (the dev add-on in `Dev/CleanQuestTracker_Tests/`) runs in game; a manual checklist covers
  the rest.
- No Lua on this machine: `pip install lupa` and `python tools/runtests.py` runs them. Without it, say the tests were
  skipped locally and left to CI.
- `tests/` and `Dev/` are not part of the add-on: not in the `.toc`, not packaged, not copied by `sync_game.py`. Copy
  `Dev/CleanQuestTracker_Tests` into `AddOns` only when the user asks; it needs a full game restart the first time.

## Testing in game
- Nothing runs from here, so a change is tried in the open game, only when the user asks, and never in a second client.
  `python tools/sync_game.py` shows what differs from the installed add-on; `--apply PATH ...` copies your files, and a
  `/reload` loads them, new pictures too. Name your files: another branch may be on trial there too.
- **Don't make backups when copying.** Git is the backup, and `sync_game.py` refuses to replace a file whose content is
  saved nowhere else. If it does, save that version (commit it on its branch) before `--force`. Saved settings are not in
  git; leave them alone.
- `/cqt fakeparty 1-4` pretends that many party members have every tracked quest (`/cqt fakeparty` turns it off), so
  party badges can be checked without a group.

## Reviews
- `pre-commit-review` skill, step 0 sizes the review: small = script plus one light diff-only reviewer; normal = full
  review in groups of about 400 changed lines; risky (migrations, `Q.SCHEMA`, presets, taint-sensitive code,
  releases) = full review at high or max effort.
- Reviewers are read-only, start from the diff, and report what they did not cover.

## Keeping token cost down
- `python tools/repomap.py` first, then slices. The largest files (`Tracker`, `Options`, `Frame`) are 45 to 70 KB each.
- Don't open `docs/readme/` (films), `Releases/` zips or `.git`. Use a subagent for broad searches so the output stays
  out of the main conversation.
- One task per session; start fresh rather than dragging a long history along.
- Keep always-loaded files (`AGENTS.md`) short. Put detail in `docs/agents/` and link it.
- When you add a Lua file, give it a header comment and `-----` section banners so the map describes it.

## Local-machine notes
`CLAUDE.local.md` (not in git) holds paths and preferences that apply to one machine. Never put them in shared docs.

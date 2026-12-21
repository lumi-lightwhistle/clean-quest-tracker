# Testing Clean Quest Tracker

The offline suites include language detection, zone labels and saved folds across client changes, UTF-8 search
and party objective counts. The in-game checks cover real data, layout and interaction.

| Layer | What it covers | Where it runs | How long |
|---|---|---|---|
| 1. Offline tests (`tests/`) | Tracked order (`Rank`), finished quests' place and sorting by difficulty (`SortFinished`), zone grouping and order (`Group`), the watch list to zone groups (`Collect`, with and without Show untracked quests), tracking and untracking a whole zone (`T.OpenZoneMenu`, `T.ZoneQuests`), where you are (`T.ReadWhere`, `T.CurrentZone`, `T.OnZoneChanged`), quest titles: colour, hover colour and type letter (`T.Title`, `T.TypeLetter`), saved icon and marker styles checked against their lists and dimmed titles (`T.PoiStyle`, `T.MarkerStyle`, `T.DimTitle`), menus, the abandon question, Show on map and shift-click with the gamepad UI on and off (`F.OpenMenu`, `F.Confirm`, `T.AbandonQuest`, `T.ShowOnMap`, `T.LinkQuest`), reaching the tracker with a controller (`F.FocusTracker`, the D-pad jumps, A, Y, X and B, combat) | CI on every PR (`lua-tests`), and `python tools/prereview.py` when this machine has Lua 5.1 or `lupa` | Under a second |
| 2. In-game self-test (`/cqttest`) | Drawn zones, re-tracking, focus mode, difficulty sorting and zone actions | In the game, by hand | About 30 seconds |
| 3. Manual checklist (below) | What neither can fake: the server, real travel, combat, a party, how it looks | In the game, by hand | A few minutes |

## Which changes need which layer

- **Every change:** layer 1 must pass (CI enforces it).
- **Quest order, zone grouping, sorting, where-you-are, focus mode or zone folding** (`Tracker/Tracker.lua` sections
  "Watched quests" and `M:LayoutContents`, `Tracker/TrackerZones.lua`, the zone events in `Core/Core.lua`): add or
  update an offline test for the new behaviour, run `/cqttest` in game, and walk the matching lines of the checklist.
- **Layout, frames, animations, quest item buttons, party badges, settings window:** the checklist lines for what you
  touched. `/cqttest` is worth a run if the change touches the list's redraw.
- **Menus, the abandon question, Show on map, shift-click, or any call into Blizzard's menu, dialog, map or chat
  code:** update `tests/test_gamepad.lua` and walk the Gamepad UI line of the checklist.
- **Reaching the tracker with a controller** (`UI/FrameGamepad.lua`, or anything it reads: the frame's parts, item
  buttons, the quest menu): update `tests/test_controller.lua` and walk the Controller line of the checklist.
- **Docs, tools or CI only:** layer 1 only.

Say in the PR which layers ran.

## 1. Offline tests

`tests/run.lua` loads every Lua file in `.toc` order on a stand-in WoW API (`tests/wow.lua`: quest log, watch list,
zone and map functions, a controllable clock and timers; frames accept any method and do nothing), sends
`ADDON_LOADED` so the settings load as in the game, then runs each `tests/test_*.lua` listed in its `SUITES`.

Run them:

```powershell
python tools/runtests.py
```

Run `python -m unittest discover -s tests -p test_zone_names.py` with Python 3.12 to test the daily zone
update separately. These tests use small local examples and never download data or open a pull request.

The Lua test runner uses `lua5.1`, `lua51`, `luajit` or a `lua` that is 5.1 if one is on the path, else the `lupa` Python package
(which carries its own Lua 5.1). On Windows the simplest setup is `pip install "lupa>=2"`: the Lua packages on `winget`
are usually 5.4, which the runner won't use because the game runs 5.1. With neither, `tools/runtests.py` exits 77
and `prereview.py` says the tests were skipped; CI still runs them. On Linux or in CI: `lua5.1 tests/run.lua`.

Adding a test: write `check("X1 what should hold", condition, detail_shown_on_failure)` in a `tests/test_*.lua` file
(add a new file to `SUITES` in `tests/run.lua`). Set up the game's side through the `WOW` table (`WOW.watches`,
`WOW.log`, `WOW.zone`, `WOW.maps`, `WOW.Advance(seconds)`); see the top of `tests/wow.lua`. Put back any setting you
change, since suites share one loaded add-on. The tests call the add-on's own functions, never a copy: file-local
ones are reached through `Q.Tracker._internal` (end of the "Watched quests" section of `Tracker/Tracker.lua`; one
defined further down is added right after its definition), and a new one a test needs goes there too. Nothing in the add-on reads that table. Before
trusting a new test, break the code it covers on purpose and see it fail.

## 2. In-game self-test

`Dev/CleanQuestTracker_Tests/` is a separate add-on for developers (it is never packaged: `.github/pkgmeta.yml`
ignores `Dev`, and `tools/deploy.ps1` doesn't copy it). Copy that folder into `Interface\AddOns\` beside
`CleanQuestTracker` and restart the game (a new add-on needs a full restart, not `/reload`).

Then, out of combat, with a fully tracked zone containing at least two visible quests and a quest in another zone, type
`/cqttest`. It prints failures as it goes and a total at the end:

- L1 your zone is drawn first
- L2 the game dropping and re-adding a watch (as a quest completes) moves nothing; tracking it again by hand after
  three seconds puts it on top of its own group
- L3 a redraw for any other reason (a quest completing) doesn't re-read where you are, and keeps the zone order
- L4 in focus mode a zone that joins the list later is folded too, its quests hidden, your zone open
- L5 opening a zone by hand ends focus mode and it stays open
- L8 turning focus on fades first; a redraw mid-fade doesn't fold early
- L6 finished quests at the bottom don't move zones
- L9 the rows on screen follow difficulty, level and tracked order, both ways, with zones on and off
- L10 untracking a fully tracked zone hides its heading, Show untracked quests brings it back, and Track zone restores the watch set.
  When close to the limit, also check the reported count and which quests filled the available slots.
- L7 everything is put back

It changes your watch list, folds, focus mode, zone grouping, Show untracked quests and sorting while it runs, then restores them,
with this character's saved quest order, afterwards: also if a step errors or combat starts, and at the next login if
a `/reload` or logout cuts the run short. Checks that need something you don't have (zones off, one zone only) are
skipped with a note rather than failed.

## 3. Manual checklist

Walk the lines that match the change. Note in the PR which ones you did.

- [ ] **Language** (also covered by the offline locale, search and party suites). On a non-English client, compare
      Automatic with the quest log. Fold a zone and switch the zone language under General. Check a city, a dungeon,
      a class heading, the current-zone pin, the zone menu, a partial tracking message and both theme samples.
      Search a displayed zone with Also match zone names on. Check accented letters, Cyrillic and East Asian text
      in the heading, edit box and highlight. Titles and objectives should keep the client language. Verify
      the saved choice after a reload and with another client language. Return to Automatic and check the folds.
- [ ] With quest 92343 or 97198 under Blackmaw Hold, switch from English to German and check for
      **Die Schwarzschlundfeste** in the heading, zone search and right-click menu. Fold it, switch back to
      Automatic and verify the same quests are still folded.
- [ ] **Quest completion on a real server:** finish an objective of a quest in the middle of a zone. The quest stays
      where it is (or moves only within its zone, per the finished-quests setting), and no zone moves.
- [ ] **Turn-in:** hand a quest in. It leaves the list; the others keep their order; a zone left empty disappears.
- [ ] **Accepting and tracking:** with sorting and Show untracked quests off, a new quest appears on top of its zone. Untracking and re-tracking by hand after a
      few seconds puts it on top again.
- [ ] **Untracked quests:** turn on Show untracked quests (Quests page, then off and on from the Quests bar's
      right-click menu). Quests the game isn't tracking appear under their zones with a blue quest icon (blue with a "?"
      when finished; the normal focused look plus a small blue dot when focused) in every icon style, and a marker on
      the right in the chosen style (Chip, Dot, Eye button; Dimmed title darkens the title instead). Switching
      the marker off removes it; the Untracked marker and Untracked icon cards (Colours page) recolour the marker and the icon.
      With difficulty sorting off and finished position set to None, new untracked quests start below tracked ones. Hovering one
      explains it; right-clicking offers Track quest, which turns it into a normal quest in the same place. With 25
      tracked, Track quest is greyed out. Clicking an untracked quest's icon to focus it shows the game's focused look.
      Fold a zone header in the quest log: check whether its untracked quests stay (the game may hide them). Turning
      the switch off removes them; /reload keeps the setting.
- [ ] **Track or untrack a zone:** right-click a zone heading with only some of its quests tracked (Show untracked quests
      on). Track zone tracks the rest, Untrack zone untracks them all; an entry with nothing to do isn't there. Near
      25 tracked, Track zone takes as many as fit and says so in chat; at 25 it is greyed out. With Show untracked
      quests off, a zone disappears when its last tracked quest leaves. A left-click still folds the zone. Hidden quests keep
      their watch state. A partial result reports how many actually changed. An empty menu never opens.
- [ ] **Sort by difficulty** (Quests page, Sorting): compare unfinished quests by title colour and then level (Colour
      titles by difficulty on). Try both directions with grouping on and off. Off restores tracked order. Finished quests
      still go to the top or bottom when set to. Level up: the order follows the new colours.
- [ ] **Quest type letters:** with a dungeon, a raid and a group (Elite) quest tracked, each shows its letter after
      the level ([60D], [60R], [60+]) in its title colour; other quests show just [60]. Turning off Show quest type
      (Quests page, greyed out while Show quest level is off) drops the letter; hovering the setting shades the titles.
- [ ] **Show quest focus icons** (Quests page). Hide quest objectives on the world map. With tracker icons on,
      click an icon to focus its quest and click again to clear focus. Toggle tracker icons off and on and check
      that the map stays unchanged. Leave tracker icons off, show map objectives and `/reload`. The tracker should
      still use the plain quest indent and the map should still show objectives. Turn tracker icons back on
      before testing the styles.
- [ ] **Quest icon styles:** try each style card under Quest focus icons (Quests page) on in-progress, finished,
      focused and untracked quests. Blizzard's original is the game's own icon; Clean and Glyph only use our own ring, dots
      and "?" (shaped like the game's); an untracked quest's icon is the same art in blue (a focused one keeps the
      lit look plus a small blue ring-and-dot). Switch Blizzard's original, Clean,
      Blizzard's original on existing rows: nothing of the other style is left behind. Look closely at each style at the
      smallest and largest icon size: the art is sharp, centred in its ring, the ring's thin dark edge even all
      round, and nothing cut off. Each icon still focuses its quest on
      click, shows its hover light, and fades with its row: fold a zone, minimise and restore, a new quest fading
      in, focus mode. Change the icon size slider. In combat with a quest item button showing, nothing errors.
      Hovering the Untracked marker settings shades only the marker (or the title, for Dimmed title), not the
      whole quest. The Chip marker is a pill with the same thin outline round its ends as along its sides.
- [ ] **Quests bar menu:** right-click the bar. The ticks for Show untracked quests and Lock position and size are
      right, Settings opens the window, and left-click still folds the list.
- [ ] **Gamepad UI** (#57): turn on the gamepad interface (`/run SetCVar("InputDeviceInterfaceStyle", 1)` reloads the
      UI; 0 turns it back off). Right-click a quest, a zone heading and the Quests bar. The add-on's popup opens beside it with the
      cursor on the first entry; the D-pad moves, A picks, B closes; ticks toggle without closing; no Open quest
      details entry. Show on map and a left-click open the map on the quest's zone. Abandon asks with Cancel first,
      naming any items; Cancel and B abandon nothing. Shift-click with chat shut does nothing; with chat open it adds
      the link. Afterwards, use the gamepad interface's own menus, map and quest log: no "blocked from an action" or
      "Interface action failed" message. With the gamepad interface off, Blizzard's own menus as before.
- [ ] **Controller** (follow-up to #57), gamepad interface on, with a taint scan (`docs/agents/quirks.md`) after each
      step: hold the Shortcuts buttons (LB and RB by default) and press D-pad Up. The cursor lands on the first quest in
      view, with A, Y, X and B prompts under the tracker. Move over 10 or more quests, with and without focus icons and
      items. The list scrolls to follow, Right reaches an item and A uses it. A on a focus icon focuses the quest (again
      unfocuses it). A on a zone heading folds it and the prompt says Expand; Left and Right walk the Quests bar's icons
      in order. A on the bar folds the list and again opens it. Y opens the quest menu and B returns to the quest.
      X on a focus icon opens the map on the quest's zone. On a tracked quest without an icon, A opens the map
      and X stops tracking when available. B leaves. While the cursor
      is in the list: a quest finishing or being added, a zone change and `/reload` leave no errors; combat starting
      gives the controller back, and D-pad Up in combat says it can't. With Blizzard's tracker shown, D-pad Up opens
      Blizzard's as before. With the gamepad interface off, nothing changes.
- [ ] **Real travel:** ride from one zone into the next. Your new zone moves to the top once, on arrival.
- [ ] **Caves and buildings:** walk into a mine or building in your zone. Nothing re-sorts.
- [ ] **Loading screens:** hearth or enter a dungeon and leave it. The list settles on the right zone after the
      loading screen.
- [ ] **Focus mode while travelling:** with the pin on, cross into another zone. The new zone opens, the old one folds.
- [ ] **/reload and relog:** quest order and folds are the same afterwards, per character.
- [ ] **Combat with a quest item button showing:** pull a mob while a quest with a usable item is listed. No errors;
      the list holds still and catches up when combat ends; the item button works in combat.
- [ ] **Party:** in a group, the party badges show the right counts and update as members progress. A badge keeps the
      same colour whether one member or the whole party has the quest, in every badge style.
- [ ] **Animations:** quests glide, zones fade and fold smoothly at each animation speed; nothing flickers.
- [ ] **Edit Mode taint:** open and close Edit Mode, then use a quest item and the world map. No "blocked action" or
      taint errors (turn on Lua errors with `/console scriptErrors 1`).

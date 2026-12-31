# The rework: its plan, and the causes still to fix

Asked for on 24 Dec 2026: much faster, much smaller, faults fixed where they start, and as good as it is now. When goals
clash, this order wins: the approved look unchanged; solid in the real game (fights, patches, Questie, Spoken); speed you
can feel; the simplest code. One stage per session. Each ends with a working add-on, every check run, the pictures
compared and the game looked at. Stage 1, the sliders of stage 3 and the faster list are out since 2.0.0 (27 Dec 2026).

**Is it worth building again? No, but three parts of it are.** What the add-on stands on is sound and stays: a redraw that looks before
it draws, one queue for redraws, a look worked out once (`Core/Themes.lua`), the effects' canvas, pages
and effects made when first used. Fixing the other causes one at a time would leave the same three faults coming back, so these are
rebuilt: how a quest is read (stage 2), what a setting does (stage 3), and what a theme is made of (stage 4).

## Stages
1. **Measure, and the first fixes.** 24 Dec 2026, on 76d8463, the state with both themes and their effects. Measured in the
   game. Fixed since: the pictures compressed (`tools/pictures.py`), drawing that costs nothing when nothing is new
   (`Core/Paint.lua`), one way to make a gradient, the list kept while its quests are the same, and nothing read of quests whose zone
   is folded. In the game and timed there on 25 Dec. After that, on what those timings showed: the dear effects' own sums (`Canvas:Line`
   and `Bend`, Pipe, Grass). In the game and timed there too. **Still to do: a fight.**
2. **One record per quest.** Read once; the look, the order and the row all use that record. Then a goal that moves on draws
   its own row where it stands, and the list is laid out again only when that row's height or a quest's place changes. Aim: under 100
   calls for a goal, not the 1,296 it still takes with every zone open. Before the first change here: a player that makes the
   same random moves (quests coming, moving on and going, folds, searches, fights) on the old copy and the new, and compares all
   that is on the list after each. The quest log's rework has one to start from.
3. **The settings window.** (The Look and Theme pages this names were drawn anew on 25 and 26 Dec: modules along the top, one tracker at the
   left, `UI/OptionsShelf.lua` to `UI/OptionsSample.lua`. The times below are the old pages'; the new ones aren't timed in the game.) The Look page's samples share what they are painted with, and are made a few a frame. Aim: no first opening
   over 30 ms, and the 2.4 MB back. **The sliders are done** (25 Dec, in the game with Darnassus, not timed there). Of the 19, seven on the Look page already drew only
   the frame while dragged; Maximum height, Zone heading size and Zone spacing now only lay the list out again (`Q.NOT_ON_ROWS`,
   `Core/Themes.lua`); Quest icon size no longer makes every row anew first, left over from before icons took their size at each
   redraw. The other eight (text size, width, scale, gaps between lines and quests, bars, indent) do change every quest, once a step: leave them.
4. **A theme is one file,** `Q.AddTheme({ ... })`, and an effect one entry beside its drawing; a missing part is an error in the tests, not
   Adventurer's in its place. Then the settings window, and each theme's drawing, load when first asked for. Agree on it first with
   the session that draws the next theme (Darnassus). What a third theme needs, so that file must be able to say it: its own row in
   `ThemeShade` (full: two halves) and three in `ThemeLines` (two strips are free); a border finish with colour stops of its own,
   where two colours meet in the dark, since blended straight into each other they make a third; and the icons' focused, unfocused
   and glow colours (`TrackerIcons.lua` has only `LIT`, and gives a theme without an entry the usual ones, silently). Its pictures are
   saved through `tools/pictures.py`.
   **What Darnassus touched besides** (25 Dec):
   - Where the colours change along its border (`OWN_STOPS`, `FrameBorder.lua`); whether the game's gold pictures are greyed before they are
     tinted (`GREYED`, `FrameFocus.lua`).
   - Its row in the list of themes (`Core/Themes.lua`), apart from its settings.
   - Its set of backgrounds, which shifts the numbers of every later one (`Core/Backgrounds.lua`): find them by name instead.
   - Its tile on the shelf of modules (`OptionsShelf.lua`), laid out for five: a sixth needs a look.
   - The tools that draw and measure: `theme_art.py`, `effects_art.py`, `poi_icons.py`, `calls.lua` and `game.lua`.
   - Tests that count themes, effects or backgrounds (`test_theme.lua`, `test_effects.lua`, `test_settings.lua`, `test_styles.lua`,
     `test_rows.lua`): they should go through the list, so a new theme is tested without touching them.
5. **Fights and motion.** One gate for what must wait until a fight is over; one clock for what moves.
6. **Make it last.** Limits that only go down, checked in `tools/prereview.py`: the size of `Media`, the Lua and the longest file are
   (`LIMITS`, 26 Dec); still to do: the calls of `tools/measure`. Long files with several jobs split where the stages before have not done so.

## Causes still to fix
Take a row out in the change that fixes it; add one when you find a cause you can't fix there and then.

| Cause | Where | Patched so far | The fix | Stage |
|---|---|---|---|---|
| What a row shows is read in three places, by three pieces of code: a new one that is forgotten in the look is a row that doesn't follow its quest | `Collect`, `M:QCQuest` (`Tracker.lua`), `ReadQuest` (`TrackerWatch.lua`) | A rule in AGENTS.md; the list's version | One record, read once | 2 |
| One goal's count lays out the whole list | `T.Update`, `M:LayoutContents` | Rows that are up to date aren't drawn (#53) | The row alone, in place | 2 |
| One quest event comes in by three routes, each with waits of its own (0.4 to 3 s): the order and the zone were once read too early (#38) | `TrackerWatch.lua`, `Tracker.lua`, `TrackerZones.lua` | A second look after 0.4 s, a look each second, 3 s of grace for a late zone | One place that hears events and says what they may have changed | 2 |
| The right-hand column is worked out by each thing in it. Badge and item button overlapped, moved or were cut off five times (#27, #32, #47, #53, #55) | `M:QCQuest`, `Party.lua`, `TrackerItems.lua`, `TrackerSpoken.lua` | Each time in the one that showed it | One list of what stands there and its width, laid from the edge inward | 2 |
| A setting draws every quest unless it says otherwise (`Q.NOT_ON_ROWS`, `Core/Themes.lua`): right for a slider that is dragged, more than a single click needs | `Changed` (`Options.lua`), `Q.Apply` | At most once a frame | Nothing more: one click is one frame. Name a new slider there when no row reads it (`tests/test_rows.lua`) | |
| The settings window has its own copy of the tracker's rows, so a change to a row has to be made twice | `O.NewSample` (`OptionsSample.lua`) | Shares the border, bands, effects | Draws them with the tracker's own parts | 3 |
| The frame's shape was known in several places (the search strip outside the border, #43; lines of different thickness, #72) | `FrameBorder.lua` (`F.ReadShape`), `FrameTheme.lua`, `Progress.lua`, `TrackerZones.lua` | One shape for the frame | Whole pixels from one helper, not `PixelsPerUnit` worked out again in each file | 3 |
| Saved settings that went away stay in the player's file (moonMist, lookZones, themeOpacity and more) | `Core/Core.lua` | | A list of what is known; the rest goes at the next schema | 3 |
| A theme is spread over 12 places in 8 files (more for Darnassus: stage 4 above) and five tests, an effect over 3 and a test. A focus effect without its own quest marks gets Adventurer's, silently | `Themes.lua`, `Backgrounds.lua`, `Effects.lua`, `ZoneArt.lua`, `FrameBorder.lua`, `FrameTheme.lua`, `FrameEffects.lua`, `FrameFocus.lua` (`PINGS`, `LEVELS`) | | One file per theme | 4 |
| All of the Lua is loaded for everybody, though most never open the settings or turn on a theme | The `.toc` | Pages and effects are built when first used | Parts that load on demand | 4 |
| Effects were wrong in the same ways each time: a 4th mask, something moved with a row, a wrong zone behind the glass | `FrameEffects.lua`, `FrameFocus.lua` | One by one | The canvas refuses what the game can't do (a 4th mask), and gives the row's place and zone | 4 |
| About 25 checks for a fight, 12 listeners for its end and three ideas of "locked". Stuck in or after a fight twice (#76, and as 1.0.0 was made) | `Frame.lua`, `Tracker.lua`, `TrackerMotion.lua`, `TrackerItems.lua`, `FrameGamepad.lua` | `F.pending`, `T.waitingForCombat`, `T.DimItems` | One gate: ask it, and it calls back when the fight is over | 5 |
| Several things move things: rows gliding, zones folding, the frame's height, the settings window. Names that flew up, lines that overlapped, a scrollbar that flashed (#76) came from two of them at once | `Q.Motion` (`Core.lua`), `TrackerMotion.lua`, `Frame.lua`, `OptionsMotion.lua` | A pause while the other runs | One clock and one owner per moving thing | 5 |

One-offs, fixed where they started, nothing left to do: item clicks (#36), difficulty colours (#41), focus icons and the world map's
setting (#65), the all-blue untracked icons (#79). Left as it is on purpose: a goal is read twice, as words and as a
count, since the game can have either first; a quest the log can't place is looked up by itself.

**Fixed at the source in stage 1:** eight ways of making a gradient, each with new colours every time (12 MB of garbage when the
Look page's effects first opened); borders, bars, titles and bands painted again on each frame and redraw, "only what changed" made by
hand in each; the log read and ranked again when a goal moved; the look at quests nobody can see; the look at a rolled-up list;
pictures saved uncompressed.

## What is slow in the game, the worst first
25 Dec, at 111 frames a second (a frame is 9 ms); ms of our own work.

| | Cause | Before | Now | Stage |
|---|---|---|---|---|
| 1 | Pipe and Grass, all the time they are on: 136 and 138 pieces bent afresh every frame, about 0.4 of every frame's 9 ms | 58.8 a second | 40 to 44 | Left as it is (below) |
| 2 | The Look page's focus effects, effects, themes and titles, the first time: every tile paints a whole tracker | 40, 36, 17 and 14, with 6, 12, 3 and 2 MB of garbage | 39, 25, 17 and 9, with 3, 9, 1.4 and 0.9 MB | 3 |
| 3 | A setting with every zone open: all 37 quests drawn again at each step of a slider | 8.7 to 9.6 | 9.0 to 9.7; for the three `light` sliders the list laid out only, 2.5 to 3.3 (that part's own timing: a slider itself wasn't timed) | Done |
| 4 | A quest that is focused, with an effect: seconds of 0.2 to 0.3 a frame | Ink 176 in 3 seconds, Drum 73, Lightning 62, Wolf 56 | 91, 62, 47, 52 | |
| 5 | Focusing a quest: one frame | 3.1 to 3.3 | 2.2 | 2 |
| 6 | One goal's count with every zone open, laid out whole | 3.2 to 3.5, 256 to 453 KB of garbage | 2.5 to 3.3, 85 to 97 KB | 2 |
| 7 | The look at 37 quests, on every quest event and each second | 0.92 | 0.46 with one zone of eleven open, 0.93 with all | 2 |

**Pipe and Grass stay drawn on every frame** (the user, 25 Dec 2026). At every second frame they cost half and look nearly the same, but
that only helps fast machines: at 60 frames a second or under a cap saves nothing. They are about 4% of a frame, off by default, and rest in a fight.

An effect that is off costs nothing. At rest without one: 0.95 ms a second before, 0.54 after stage 1 (but see "Not explained" below).

## Numbers
**In the game:** 25 Dec, a character with 37 quests in 11 zones, 98 to 115 frames a second, 76d8463 and stage 1 with 10 minutes between them
(`CQM.all()`). The middle of 6 to 15 readings.

| ms | Plain | Now | Adventurer | Now | Thunder Bluff | Now |
|---|---|---|---|---|---|---|
| A look, nothing new, one zone open | 0.91 | 0.46 | 0.91 | 0.55 | 0.90 | 0.47 |
| Laid out, nothing new, one zone open | 2.29, 213 KB | 1.46, 41 KB | 2.76, 297 KB | 1.89, 52 KB | 2.69, 297 KB | 1.66, 52 KB |
| Everything drawn, one zone open | 3.26 | 2.86 | 3.82 | 3.15 | 3.67 | 3.12 |
| Laid out, nothing new, all open | 3.24, 256 KB | 2.51, 85 KB | 3.54, 453 KB | 3.25, 97 KB | 3.50, 453 KB | 2.74, 97 KB |
| Everything drawn, all open | 8.73, 539 KB | 9.72, 339 KB | 9.53, 758 KB | 9.19, 359 KB | 9.57, 758 KB | 9.01, 359 KB |
| Fold or open a zone, all of it | 12.1 | 7.8 | 14.6 | 9.8 | 14.6 | 9.1 |
| Focus a quest, no effect, its frame | 2.8 | 1.9 | 3.2 | 2.2 | 3.3 | 2.2 |

| The settings window, first time | Before | Now |
|---|---|---|
| Open | 5.2 | 6.5 |
| Look, Quest list, Quest style, Size & spacing, Party | 17, 5, 4, 5, 3 | 17, 5, 4, 5, 3 |
| Look page: Background, Border, Colours, Icons, Text | 5, 6, 13, 2, 3 | 5, 7, 3, 2, 2 |
| Look page in Adventurer: Title, Effects, Focus effects | 14, 36, 40 | 9, 25, 39 |

Again, all of them are under 3 before and after. The effects had two goes, stage 1 and then their own sums
(`CQM.effects()`, 109 to 115 frames a second):

| ms | 76d8463 | Stage 1 | Their sums too |
|---|---|---|---|
| Pipe, a second of it | 58.8 | 50.0 | 40 to 44 |
| Kite, Kodo, Thunder, Windmill, a second of each | 14.6, 9.6, 7.9, 5.2 | 13.8, 9.7, 7.4, 5.2 | 11.0, 8.2, 8.1, 5.5 |
| A frame by itself: Pipe, Grass | | 0.347, 0.325 | 0.280, 0.267 |
| Darnassus's (25 Dec 2026): Pond, Wisp, Nightsaber, Butterflies, Boughs | | | 0.077, 0.062, 0.036, 0.026, 0.023 |
| Kite, Coast | | 0.064, 0.063 | 0.049, 0.060 |
| Kodo, Thunder, Gryphon, Windmill, Compass, Spyglass, Undiscovered | | 0.027, 0.022, 0.016, 0.010, 0.008, 0.006, 0.006 | the same, to 0.001 |
| On a focused quest, 3 seconds: Ink, Drum, Lightning, Wolf | 176, 73, 62, 56 | 161, 72, 63, 54 | 91, 62, 47, 52 |
| The others there | | 15 to 44 | the same |

The moving backgrounds (gone since 27 Dec 2026) were the game's own animations and cost next to nothing: 0.97 to 1.06 a second against 0.99 for Plain; Moonwell, Wisps
(gone since) and Snow 1.2 to 1.3.

**Not explained:** in that last run a tracker with nothing moving took 0.93 to 1.2 a second, where it took 0.54 the run before. The difference is one
more look at the quests each second. The code that changed in between is switched off then, so most likely an event of the game (or
another add-on's doing) asks for it. `CQM.why()` counts the looks and names the events: run it the next time in the game.

**The price of remembering** (`Core/Paint.lua`): 0.4 MB more memory after a login (3.0 to 3.4), 2.4 MB more once every settings page has been open (5.4 to 7.9).
Stage 3 has to win that back: samples that share what they are painted with.

**Offline:** what each thing asks of the game (`tools/measure`), 35 quests in 5 zones, 76d8463 and now. The same on every machine, so
it can't be wrong by what else is running, but it says nothing about time (Measuring again).

| Facts read + calls to frames | Plain | Now | Adventurer | Now |
|---|---|---|---|---|
| A look, one zone open | 853 | 349 | 853 | 349 |
| Laid out, nothing new, one zone open | 1,054 + 203 | 401 + 203 | 1,056 + 311 | 403 + 226 |
| A goal of a folded zone moved on | 1,054 + 203 | 349 + 0 | 1,056 + 311 | 349 + 0 |
| A goal on the list moved on, all open | 1,075 + 448 | 926 + 370 | 1,079 + 647 | 930 + 414 |
| Everything drawn, all open | 1,789 + 4,018 | 1,789 + 1,288 | 1,861 + 6,087 | 1,861 + 1,502 |
| The frame, for a setting | 186 | 180 | 878 | 474 |
| A frame of the height easing | 10 | 4 | 592 | 119 |
| A step of a slider with its window open | | 1,824 + 1,331 | | 1,897 + 1,670 (Thunder Bluff) |
| The same, `light` | | 940 + 386 | | 943 + 550 (Thunder Bluff) |
| The same with a border, or with Clouds | 412, 666 | 80, 163 | | |

**Size**

| | Released 1.1.1 | 76d8463 | 25 Dec | |
|---|---|---|---|---|
| Pictures | 18.1 MB | 42.6 MB (102 files) | 10.9 MB (101) | the 54 replaced ones and an unused one are out; `tools/prereview.py` keeps it so |
| Lua | | 872 KB | 878 KB | `Core/Paint.lua` is new; stages 2 to 4 are what makes it smaller |
| What players download | 3.0 MB | 5.4 MB | 2.2 MB | |
| Lua in memory | | 1,610 KB | 1,624 KB | settings window 481, themes and effects 294, zone names 125 |

A picture is in the graphics card's memory only while something shows it: as a TGA with 4 bytes a pixel, now with 1 or a half.

Not measured: a login by itself (the longest frame of ours since the game started was 118 ms, most likely that one); a fight;
the graphics memory in use.

**Against 1.1.1, offline** (26 Dec, `feat/settings-cards`, all that is new since: five modules, the settings window drawn anew). Two versions
on one machine in turns, so compare the columns; the game's own times are others.

| | 1.1.1 | 26 Dec |
|---|---|---|
| Download, installed | 2.8, 18.7 MB | 2.6, 16.5 MB |
| Lua, lines | 15,179 | 27,593 |
| Loading the Lua | 26 ms | 48 ms |
| Memory once 35 quests are listed | 2.4 MB | 3.7 MB |
| 35 quests, all open: a look; laid out; everything drawn | 0.51, 1.96, 9.7 ms | 0.52, 1.99, 7.0 ms |
| The same with 140 quests | 2.26, 7.6, 38 ms | 2.28, 7.1, 27 ms |
| A goal of a folded zone moved on | 1.35 ms | 0.21 ms |
| The settings window, first time | 17 ms | 21 ms, 26 in Darnassus |

Of the 2.0 MB the compiled Lua takes, the settings window is 0.6 and the themes and effects 0.4, for everybody: loading those when first asked
for (stage 4) is the most there is to win. Players have the modules since 2.0.0 (schema 28; 1.1.1 had 8), so the steps for schemas 9 to 27 in `Core/Core.lua` and
`Core/Themes.lua`, which no release ever saved, can become one now. Not done.

**The mouse, scrolling and clicks, offline** (26 Dec, `perf/list-speed`: 13 quests, 6 with items, Original; calls to the game). A hover's art
remembers what it drew, a glide asks where the list is once instead of per row, and quest items stay on their quests.

| | Before | After |
|---|---|---|
| The mouse comes to a quest | 130 | 10 |
| From its name to its goals | 139 | 19 |
| The end of a wheel's glide | 148 | 69 |
| A quest focused | 420 | 293 |
| A zone folded, the second after | 813 | 535 |
| Laid out, nothing new | 344 | 212 |
| Memory for one hover, in and out | 13 KB | 2.5 KB |
| Items missing while in view, five quick turns of the wheel | up to 0.5 s | never |

Not timed in the game yet.

## Measuring again
- **Offline:** `python tools/measure/run.py calls`, and with a folder for an older version (`git archive COMMIT | tar -x -C FOLDER`);
  `python tools/measure/run.py size`.
- **In the game,** out of a fight, somewhere quiet, **the game in front the whole time** (behind another window it runs at 20 to 30 frames
  and everything reads twice too high), nothing else heavy running (other sessions' films and tests count); before and after straight after each other. Make a box to paste in:
  `/run CQM={} local b=CreateFrame("EditBox","CQMBox",UIParent,"InputBoxTemplate")b:SetPoint("TOP",0,-10)b:SetSize(400,20)b:SetMaxLetters(0)b:SetScript("OnEnterPressed",function(b)loadstring(b:GetText())()end)`
  Paste what `python tools/measure/run.py kit` prints, Enter. Then in that box `CQM.all()`: 7 minutes, the
  same for a before and an after, each after a `/reload`. `CQM.effects()` for what moves, 6 minutes. Or by themselves `CQM.run1()` (the list), `CQM.run2()` (backgrounds and effects), `CQM.run3()`
  (the settings), `CQM.run4()` (every zone open), each when the one before says done. They put your settings back;
  `CQM.same()` checks that. `CQM.copy()`, then Ctrl+C, takes the readings; what is typed then goes into the kit until `CQMBox:Hide() CQMOut:Hide()`.
  `/reload` when finished.
- **What not to trust.** Calls counted offline are not time: a call to a picture costs about 0.0002 ms, and our own Lua is most of the
  rest. Everything drawn with every zone open went from 5,807 calls to 3,077 and got at most 6% faster. Count to see whether work is done
  twice; time to see whether it matters. And look at the frame rate first: the same work read 3 times dearer on 24 Dec, at 24 to 36
  frames a second, than on 25 Dec at 111.
- **The effects:** `python tools/measure/run.py effects FOLDER` times our sums in two versions, in turns; `run.py drawn FOLDER` compares every
  picture they draw.
- **The looks:** draw the tracker's scenes with the theme kit from before and after, and compare them pixel by pixel. Stage 1's changes to
  the Lua left 187 of 187 the same.

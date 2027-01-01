# Testing Clean Quest Tracker

The offline suites include language detection, zone labels and saved folds across client changes, UTF-8 search
and party objective counts. The in-game checks cover real data, layout and interaction.

| Layer | What it covers | Where it runs | How long |
|---|---|---|---|
| 1. Offline tests (`tests/`) | Tracked order (`Rank`), finished quests' place and sorting by difficulty (`SortFinished`), zone grouping and order (`Group`), the watch list to zone groups (`Collect`, with and without Show untracked quests), tracking and untracking a whole zone (`T.OpenZoneMenu`, `T.ZoneQuests`), where you are (`T.ReadWhere`, `T.CurrentZone`, `T.OnZoneChanged`), quest titles: colour, hover colour and type letter (`T.Title`, `T.TypeLetter`), saved icon and marker styles checked against their lists, Original's title: its styles, colours, shade and the number of quests in your log (`tests/test_titlebar.lua`), the focused icon's colours and dimmed titles (`T.PoiStyle`, `T.MarkerStyle`, `T.NewPoiArt`, `T.DimTitle`), themes: what each starts from, changing one, telling, putting back and undoing the changes, what each module keeps for itself, what carries over from older versions, and what draws one (`F.NewThemeTitle`, `F.NewThemeList`) (`Q.Resolve`, `Q.Set`, `Q.SetTheme`, `Q.IsChanged`, `Q.ResetModule`, `Q.WithLook`), backgrounds: one for each theme, their speeds and their pictures (`Q.Background`, `Q.OpacityKey`, `Q.BackgroundSpeed`), the themes' effects: which is on, that each draws at any moment and leaves nothing behind, and when one plays on a focused quest (`Q.Effect`, `Q.FocusEffect`, `F.NewStage`, `F.NoteFocus`), the hover's default (`T.HoverStyle`), how its light, its lines and its tooltip come and go (`T.ShowHover`, `T.HideHover`, `tests/test_hover.lua`), quest timers (`T.AddTimer`), the bar beside the tracker for those out of sight (`F.CheckTimers`, `F.GoToQuest`), what draws the list again and how much of it (`T.CheckQuests`, `T.MarkChanged`, `T.Update`), which rows a redraw draws or keeps (`M:LayoutContents`, `M:QCQuest`, on a small copy of the rules of Blizzard's tracker module), which quest log a click opens (`T.ShowOnMap`), **every setting** changed by hand in the settings window, without a theme and in each: what is saved, that nothing else is, how Undo says it and takes it back, the arrow that goes back to what is saved, that the window's own tracker shows it and the real one only once it is saved, every choice and both ends of every slider, all of it again without a mouse, the real tracker's size, and that what moves does, and stands still when it should (`tests/test_every_setting.lua`), the window itself: pages, search, the zone maps' card and the note about it, lines that open, close and wait, a click on each part of its tracker, trying, the modules along its top and what is changed in each, resetting one, the colour wheel (`tests/test_settings.lua`), what isn't saved yet: the bar, the blue marks, showing another module, what is tried on the real tracker, commands meanwhile, and the question on closing (`tests/test_save.lua`), how it moves and stops, and what a press, a drag, the wheel, the arrow keys and Undo do (`O.Motion`), menus, the abandon question, Show on map and shift-click with the gamepad UI on and off (`F.OpenMenu`, `F.Confirm`, `T.AbandonQuest`, `T.ShowOnMap`, `T.LinkQuest`), reaching the tracker with a controller (`F.FocusTracker`, the D-pad jumps, A, Y, X and B, combat) | CI on every PR, and `python tools/prereview.py` when this machine has Lua 5.1 or `lupa` | About ten seconds |
| 2. In-game self-test (`/cqttest`) | Drawn zones, re-tracking, focus mode, difficulty sorting and zone actions | In the game, by hand | About 30 seconds |
| 3. Manual checklist (below) | What neither can fake: the server, real travel, combat, a party, how it looks | In the game, by hand | A few minutes |

## Which changes need which layer

- **Every change:** layer 1 must pass (CI enforces it).
- **Quest order, zone grouping, sorting, where-you-are, focus mode or zone folding** (`Tracker/Tracker.lua` sections
  "Watched quests" and `M:LayoutContents`, `Tracker/TrackerZones.lua`, the zone events in `Core/Core.lua`): add or
  update an offline test for the new behaviour, run `/cqttest` in game, and walk the matching lines of the checklist.
- **Anything new on a quest's row, or a new reason to redraw:** read it in `Tracker/TrackerWatch.lua`, add it to
  `tests/test_redraws.lua` (R10), and walk the Progress line of the checklist. How a row is kept as it is:
  `tests/test_rows.lua`.
- **Layout, frames, animations, quest item buttons, party badges, settings window:** the checklist lines for what you
  touched. `/cqttest` is worth a run if the change touches the list's redraw.
- **Menus, the abandon question, Show on map, shift-click, or any call into Blizzard's menu, dialog, map or chat
  code:** update `tests/test_gamepad.lua` and walk the Gamepad UI line of the checklist.
- **Reaching the tracker with a controller** (`UI/FrameGamepad.lua`, or anything it reads: the frame's parts, item
  buttons, the quest menu): update `tests/test_controller.lua` and walk the Controller line of the checklist.
- **The settings window with a controller** (`UI/OptionsGamepad.lua`, or a new kind of control): `tests/test_pad.lua` walks every page
  with the D-pad and fails when something can't be come to. A new setting made of the controls there are needs nothing.
- **A new setting:** `tests/test_every_setting.lua` takes it from `O.SETTINGS` by itself. It fails until the window's own tracker shows it, or its name is in
  `ELSEWHERE` there with the reason why it can't.
- **Docs, tools or CI only:** layer 1 only.

Say in the PR which layers ran.

## 1. Offline tests

`tests/run.lua` loads every Lua file in `.toc` order on a stand-in WoW API (`tests/wow.lua`: quest log, watch list,
zone and map functions, a controllable clock and timers; frames accept any method and do nothing), sends
`ADDON_LOADED` so the settings load as in the game, then runs each `tests/test_*.lua` listed in its `SUITES`.
The settings suites use a stand-in window (`tests/window.lua`): frames that know their parent, place and what is shown, and a hand
that moves the mouse, presses, drags and turns the wheel over them. It has no pictures: what stands out past an edge or
over something else is still for the eye.

Run them:

```powershell
python tools/runtests.py
```

`prereview.py` also runs `tests/test_zone_names.py`, the tests of the daily zone name update: small local examples, no
downloads. By itself: `python -m unittest discover -s tests`.

The Lua test runner uses `lua5.1`, `lua51`, `luajit` or a `lua` that is 5.1 if one is on the path, else the `lupa` Python package
(which carries its own Lua 5.1). On Windows the simplest setup is `pip install "lupa>=2"`: the Lua packages on `winget`
are usually 5.4, which the runner won't use because the game runs 5.1. With neither, `tools/runtests.py` exits 77
and `prereview.py` says the tests were skipped; CI still runs them. CI uses `lupa` too.

Adding a test: write `check("X1 what should hold", condition, detail_shown_on_failure)` in a `tests/test_*.lua` file
(add a new file to `SUITES` in `tests/run.lua`). Set up the game's side through the `WOW` table (`WOW.watches`,
`WOW.log`, `WOW.zone`, `WOW.maps`, `WOW.Advance(seconds)`); see the top of `tests/wow.lua`. Put back any setting you
change, since suites share one loaded add-on. The tests call the add-on's own functions, never a copy: file-local
ones are reached through `Q.Tracker._internal` (end of the "Watched quests" section of `Tracker/Tracker.lua`; one
defined further down is added right after its definition), and a new one a test needs goes there too. Nothing in the add-on reads that table. Before
trusting a new test, break the code it covers on purpose and see it fail.

## 2. In-game self-test

`Dev/CleanQuestTracker_Tests/` is a separate add-on for developers (it is never packaged: `.github/pkgmeta.yml`
ignores `Dev`, and `tools/sync_game.py` doesn't copy it). Copy that folder into `Interface\AddOns\` beside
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

**How long a click takes:** with the same add-on installed, `/cqttest click`, then click a quest in the tracker. It
says how long the frames after it were, what the tracker's list did, and which add-ons used the time (the client's own
profiler). `/cqttest click old` does the same click the way it was before the list learned to look first (all but a
redraw for every frame of a change in height, so it was a little worse still), for a before and after on one machine,
and `/cqttest play` watches ten seconds of anything else. Close the quest log between clicks, and don't count the
first click after a login.

With nothing installed, and so also for the version players have now, this chat line gives the longest frame of the next
five seconds: paste it, then click a quest (at 60 frames a second a frame is 17 ms).

```
/run local f,w,t=CreateFrame("Frame"),0,0 f:SetScript("OnUpdate",function(s,e)t=t+e if t>.5 then w=math.max(w,e)end if t>6 then s:Hide()print("Longest frame:",math.floor(w*1000+.5),"ms")end end)
```

## 3. Manual checklist

Walk the lines that match the change. Note in the PR which ones you did.

- [ ] **Messenger** (`UI/Messenger.lua`, `UI/MessengerCast.lua`): `/cqt messenger` on Original and on a look with a frame. Seen in the game 28 Dec 2026 on Original, but for a fight, the tracker at the left, and looks with a frame. The owl is white with a hint of teal, and whole, about twice as tall as the title bar, and lands with its claws on the
  top edge of its own box, at the end by the tracker (the same in every look: the box beside the tracker, its line level with the border, or on Original with the line under "Quests"; our icon and name beside its hello; new on 30 Dec 2026, looked at in the game by the user that day ("Looks good"); not known to be tried: every theme, and the tracker at the left), without a jump as it lands or takes off. Both buttons; Show me has three cards. Each
  piece of news as a link: the settings open clear of the owl and its words, the right card is lit for a while, the owl stays, and Got it sends it away. A fight while its words are there: it comes again soon after, until it was answered or its words
  stood there for a minute with you at the game; hands off the mouse, it waits. As a new player (no saved settings) it comes too. The tracker at the left of the screen, and right under its top. Animation speed Off: it comes just the same.
- [ ] **Language** (also covered by the offline locale, search and party suites). On a non-English client, compare
      Automatic with the quest log. Fold a zone and switch Heading language (General page). Check a city, a dungeon,
      a class heading, the current-zone pin, the zone menu, a partial tracking message and the themes' pictures.
      Search a displayed zone with The tracker's search finds zones too on. Check accented letters, Cyrillic and East Asian text
      in the heading, edit box and highlight. Titles and objectives should keep the client language. Verify
      the saved choice after a reload and with another client language. Return to Automatic and check the folds.
- [ ] With quest 92343 or 97198 under Blackmaw Hold, switch from English to German and check for
      **Die Schwarzschlundfeste** in the heading, zone search and right-click menu. Fold it, switch back to
      Automatic and verify the same quests are still folded.
- [ ] **Quest completion on a real server:** finish an objective of a quest in the middle of a zone. The quest stays
      where it is (or moves only within its zone, per the finished-quests setting), and no zone moves.
- [ ] **Progress:** kill, loot and collect for a quest: its count and bar follow at once, or within a second. So do a
      quest finishing, money for one that asks for it, a party member taking it (the badge), focusing another quest
      (both icons) and a level up (title colours). With Spoken on, its play buttons stay on the same quests.
- [ ] **Clicking a quest with Clean Quest Log on:** its window opens at the quest with the map in it, also from the
      right-click menu, while its window is open already, and in combat (the map joins after). With it off, the game's
      quest log opens at the quest as before.
- [ ] **Turn-in:** hand a quest in. It leaves the list; the others keep their order; a zone left empty disappears.
- [ ] **Accepting and tracking:** with sorting and Show untracked quests off, a new quest appears on top of its zone. Untracking and re-tracking by hand after a
      few seconds puts it on top again.
- [ ] **Untracked quests:** turn on Show untracked quests (Quest list page, then off and on from the Quests bar's
      right-click menu). Quests the game isn't tracking appear under their zones with a blue quest icon (blue with a "?"
      when finished) in every icon style; when focused, the focused look all in blue, with no small dot. A mark is on
      the right as chosen (A label, A dot, An eye; A fainter name darkens the name instead), and none with No mark.
      Untracked quests (Colours page) recolours the mark and the icon together.
      With Sort quests on Don't sort and finished quests staying where they are, new untracked quests start below tracked ones. Hovering one
      explains it; right-clicking offers Track quest, which turns it into a normal quest in the same place. With 25
      tracked, Track quest is greyed out. Focus in its right-click menu shows the focused look in blue; clicking its icon makes the game track it first, so it shows as tracked.
      Fold a zone header in the quest log: check whether its untracked quests stay (the game may hide them). Turning
      the switch off removes them; /reload keeps the setting.
- [ ] **Track or untrack a zone:** right-click a zone heading with only some of its quests tracked (Show untracked quests
      on). Track zone tracks the rest, Untrack zone untracks them all; an entry with nothing to do isn't there. Near
      25 tracked, Track zone takes as many as fit and says so in chat; at 25 it is greyed out. With Show untracked
      quests off, a zone disappears when its last tracked quest leaves. A left-click still folds the zone. Hidden quests keep
      their watch state. A partial result reports how many actually changed. An empty menu never opens.
- [ ] **Sort order** (Tracker settings, Sorting page): compare unfinished quests by the colour of their names (Quest titles on By
      difficulty) and then level. Try both directions with grouping on and off. Recently tracked restores tracked order. Finished quests
      still go to the top or bottom when set to. Level up: the order follows the new colours.
- [ ] **Quests from other zones** (Tracker settings, Sorting page; on at first): have a quest listed under another zone that is done or
      handed in where you are. It moves to your zone, after the zone's own, under "Also here", and the counts of both zones follow. Finish its goal
      there: it stays until you leave the zone, and is back under its own then. A dungeon's quests stay under the dungeon until they are finished;
      inside a dungeon nothing moves. In Darnassus or Thunder Bluff a quest handed in at the city's edge comes too. In Westfall, Deliveries to Sven (Duskwood) stays under Duskwood. Fold your zone: the line goes with it. Hand one in with another below it: the line stays where it is. The mouse on "Also here" says what it is, and a click does nothing.
      Look at it in Original, Framed and a theme. General tells of it once ("New: quests from other zones") though it is on, on a card with a gold line and a light that breathe slowly.
- [ ] **Quest type letters:** with a dungeon, a raid and a group (Elite) quest tracked, each shows its letter after
      the level ([60D], [60R], [60+]) in its title colour; other quests show just [60]. Level before names
      (Quest text page) without the type drops the letter, and on its first choice the level too; hovering the setting shades the titles.
- [ ] **Show quest icons** (Quest icons page). Hide quest objectives on the world map. With tracker icons on,
      click an icon to focus its quest and click again to clear focus. Toggle tracker icons off and on and check
      that the map stays unchanged. Leave tracker icons off, show map objectives and `/reload`. The tracker should
      still use the plain quest indent and the map should still show objectives. Turn tracker icons back on
      before testing the styles.
- [ ] **Quest icon styles:** try each picture under Icon style (Quest icons page) with no theme and in each theme on in-progress, finished,
      focused and untracked quests. There are three in every module: Blizzard's, Clean and Glyph only. Adventurer, Thunder Bluff and
      Darnassus start with Clean. Changing the icon moves no quest, nor does focusing one. Play each focus effect with Clean (Quest icons page): Coin flip flips the icon, and the others land on its middle.
      Clean's focused centre is sage in Thunder Bluff, and soft gold elsewhere. Blizzard's is the game's own icon; Clean and Glyph only use our own ring, dots
      and "?" (shaped like the game's); an untracked quest's icon is the
      same art in blue (a focused one keeps the lit look, all in blue, glow included, with no dot; Blizzard's own shows again once
      the quest is tracked). Switch Blizzard's, Clean,
      Blizzard's on existing rows: nothing of the other style is left behind. Look closely at each style at the
      smallest and largest icon size: the art is sharp, centred in its ring, the ring's thin dark edge even all
      round, and nothing cut off, nor the light round a focused one: in Original, the first and the last quest too, zones off as well. Each icon still focuses its quest on
      click, shows its hover light, and fades with its row: fold a zone, minimise and restore, a new quest fading
      in, focus mode. Change the icon size slider. In combat with a quest item button showing, nothing errors.
      Hovering Untracked marker (Quest icons page) shades only the mark (or the title, for Dimmed title), not the
      whole quest. The label is a pill with the same thin outline round its ends as along its sides.
- [ ] **Updating from 1.0.0 or 1.1:** with a border or a background you are on Framed and it looks as it did but for its lines (a background without a border has none), and Original has neither. A plain tracker looks as it did but for its title's line, with the background, text edge, border, corners
      and colours it had, and no theme is on. Only corner flourishes and the crest are gone, a silver border is a line now, and
      an untracked marker and icon that had two colours share one. With Moonglow on before: the plain tracker as it was left, and
      one line in the chat, once, that says so.
- [ ] **Modules** (the tabs along the top of the settings window). With your own colours, border and icon style set, choose each theme and then Original:
      it is exactly as before, with nothing of the theme left (title picture, bands on the zones, Quests title, zone counts, arrow, minimise
      button, header icons, scrollbar, search box, unlock strip). In each theme, look at a background and a border on and
      off in every pairing, minimised, unlocked, searching, scrolled, with segmented bars, a folded zone, sections off, and the
      smallest and largest width: the title picture follows the border's corners, its line and the ones under the zones are thin and
      even at any UI scale, the bands move with their zones as one folds, and the title's words are in the middle. Change colours,
      the border, the icons and the background in each: the others keep their own, also after /reload, and the text's size, spacing, icons, bars and badge
      too. Each tab says how many settings were changed in it. Reset one thing with the arrow after its name, then all of it with Reset this module, and Undo each. Every border in every theme, but
      Blue-green only in Thunder Bluff, each at its thinnest and thickest and with Corner radius at 0 and at its most.
      Hover a quest with a finished goal and leave: its words fade back. Reset all settings (General page) in a theme,
      with a width you chose, goes back to the plain tracker without an error. After a theme and back, Edit Mode's text size
      for the game's tracker still resizes the Quests title.
- [ ] **Title bar icons** (Title bar page). In every module choose Polished, Soft and Running colours: the preview changes at once, the tracker when you
      save, and each module keeps its own. On the tracker each button lights up under the mouse, goes down a little as you press it, and stays lit while what
      it turns on is on: the pin, focus mode, and the padlock while unlocked. The arrows turn round as all zones open, and the minus is a plus while minimised.
      With a controller, the button it is on can be told from the others.
- [ ] **Zone maps** (a theme on). Each heading has its own zone's map, with a place's name between the zone's name and its count, and
      it goes on behind an open zone's quests with no step between the two. Dungeons and raids have a painting. The words and counts
      read on all of them, at 60% and at 100%. A place you haven't explored is blank there, as on the game's map; explore some of it and it
      fills in within a second. Fold and unfold zones, scroll, search, minimise, change the width and the text size: the maps go with their headings, and nothing
      jumps or stutters. With no picture, no border and neither. Drag Heading map and Quest map (Background page): both trackers follow the
      hand; at 0% there is no map. Choose each background on the Title bar page, None too; no other theme's picture is there. With each: narrow and wide, square and very round corners, no border, neither border nor background, minimised, and with the search open. Each theme keeps its own, also after /reload. Closed
      headings are as tall as open ones. With Zone style on Flat every heading has a faint line at its foot with a dark one under it, each as strong as the next at any UI scale. Folding a zone, the map behind its quests fades out with them. With Group quests by zone off
      there are no maps, and both sliders say under their names that they require it. Pointing at a closed zone's heading lights up its map, and leaving it puts it back. In combat nothing errors.
- [ ] **Background effects** (Background page, a theme on; Framed has those of all three, and requires a border or a background). Point at each picture: the window's tracker moves, and goes back to the saved one as you
      leave. Keep each in turn and look at the tracker itself, with a long list, one quest, all zones folded, the smallest and largest
      width, a border and none, scrolled, minimised and back: nothing sticks out past the border, and the words read. Compass turns as you do,
      and sways in a dungeon. Undiscovered, Spyglass and Gryphon follow you into another zone. Foreground effect (Prairie grass, Peace pipe) puts them plainly in front, the words still read, and
      quests can still be clicked. Effect intensity follows the hand. Get into a fight: it fades out, and comes back after. Animation speed Off: it can be
      chosen, and plays all the same. Frame rate with each, against None.
      Darnassus: the Wisp and the Violet boughs are the game's own files, so they show at all. The Wisp keeps off the words but in its
      sprint, leaves and comes back without a blink at the edge, and settles again after a zone folds or the list gets longer.
- [ ] **Spyglass, Undiscovered and Pin drop without zone maps** (Background and Quest icons pages, Adventurer or Framed). With Quest map off they are grey and say "Requires zone maps
      turned on" under the mouse. A click on "Turn them on" switches Quest map on and chooses the effect, and one Undo takes both back. Choose one with it on, then switch it off: the effect goes, the choice stays and says what it requires; switched on again it is back.
- [ ] **Spirit wolf and White stag.** On a quest of one line, one with a goal and one with several: they are no taller than the quest, and only the stag's leap goes a little over it.
- [ ] **Focusing a quest** (Focus effect, Quest icons page; Framed and Original have those of all three themes). With each effect click a quest's icon in the tracker, on the map and in the quest log, once with each icon style: it
      plays once, where the quest is, and the icon, title and words are as they were after it. Focus another while it plays, scroll, fold the zone,
      minimise. Put another module on, save, and click a quest at once: it plays. Nothing plays in the first 3 seconds after /reload or a loading screen, or in combat. With Animation speed Off it can be chosen, and plays all the same. In the window it plays on the tracker's first quest.
- [ ] **The settings' pages.** Go from module to module: the names in the list stay where they are (Original has no Border), and each opens on Title bar the first time. On each page the cards have round corners
      without a seam at any UI scale, also while the page rolls, a colour opens under its line, or a choice makes a line come or go. The light under the mouse goes from edge to edge of its card, or of its half. A module's
      pages have only what is its own; what is the same in every module is behind the first, blue tab. Beside each other: what each does is said over the tracker. Change both of two side by side: each has its own blue "was ..." and arrow, clear of its control.
      Hover style, Text shadow and Untracked marker show what each choice looks like, with the game's pointer on the quest in Hover style. Search highlight colour: changed in one module it is the same in all, after /reload too.
- [ ] **The window's own tracker.** It stands on a picture of a forest path, sharp and without a gap at its edges, always in the same place, and the game doesn't show
      through the window anywhere, also while pages turn. Dragging the picture moves the window. It opened beside the real tracker, not over it, and
      steps aside while you drag the real one (Unlock, Size & position page). Point at each part: a thin line goes round its places, the
      line under the module's name says what it is, its page is lit in the list, and a click opens that, and the line goes at once: the title bar and its artwork, a zone's name, its number, quest names by hard and finished, goals,
      bars, icons, the party badge, a quest you don't track, the border's edge, the ground, what moves. Resting on a colour or a picture
      changes that tracker only, and goes back once the mouse has left; crossing them quickly changes nothing, and going from one to the next never shows the
      saved one in between. A click changes the real one at once, and doesn't hold the game up. The last square opens the
      game's colour wheel over the window, under the tracker: both trackers follow as you drag; Okay keeps the colour; Cancel, Esc and a click
      beside it put back the one before; closing the settings closes it. It stands in the middle of the screen again when
      something else opens it. With the gamepad interface on, that square isn't there. Close the window, change something with `/cqt`, and open it
      again: everything on it is up to date.
- [ ] **Text shadow** (Title bar, Zone headings and Quest text pages). With no theme and in each choose all three on each page: only its own
      words follow, at once (the Quests title and the quest count; zone names and their numbers; quests, goals and party badges), and the
      game's own without a theme leaves no trace of the others. Each theme keeps its own after switching and /reload. Who had chosen an outline
      before the update has it on all three. Bold headings (Zone headings page): still bold with a shadow, and dimmed with an outline. A zone name in another
      script (Heading language, General page) shows letters, not boxes, in all three.
- [ ] **Zone style** (Background page, in the card Zones, in Framed and in each theme). Sunken: the quests lie lower than the headings, the shadow has no hard edge or seam, and the edge of the next heading
      is as strong under each zone, at any UI scale. The last open zone runs into the border. Fold and open zones: the shadow goes with the quests, and the line under the heading comes back. With
      zone maps on and off, very round corners, scrolled, minimised and back, a zone of one quest. No background: the setting waits, and it looks Flat. Flat in Framed has
      one gold line under each heading. Then go through the modules: the list hardly moves. Zone spacing from one end to the other: snug to roomy. Quest area padding (Sizes & spacing and Zone headings pages) moves only the room above and below each zone's quests, the last zone's too. Its number is 8 with Comfortable and 5 with Compact in every module, whichever Zone style is on, and stays as that changes.
- [ ] **Quest area padding in Original** (Sizes & spacing page). After updating, the first quests are 1 lower, and nothing else has moved; with your own Quest spacing nothing has. From 3 to 20: the first quest goes down from the heading's line and, over 7, the next heading
      goes as far from the last quest; folded zones stay as close as they were. With the mouse on the slider the room over the first quest and under the last is yellow, in every module. With both zone maps on, the last zone's map ends below its last quest. With Zone headings' maps on, a zone's last quest is as far from the next heading's map as the first is from its heading's line; switched on or off, the list moves at once.
- [ ] **Sizes & spacing.** The names at the left stay clear of the sliders, also in another language's font; under the mouse only that slider's part is lit. With grouping, bars and the border off, each says what it needs.
- [ ] **The other settings pages.** Change every setting on Colours, Zone headings, Quest text and Title bar & search: what it was stands between its name and its control, and on neither. On Background in Framed
      switch on an effect and off again: its strength comes in beside Opacity and goes; no name is on a number.
- [ ] **Quest count.** Go on the title bar and off it again over the minimize button, over the top, and with its right-click menu open: the buttons go and the count is back.
- [ ] **Original's title** (Title bar page). Go through the five styles, and a few colours with Band, Scroll and Pressed: the colours open by themselves, and each style keeps its own. In each
      style: the mouse on the title and off again, scroll the list, search, minimise, make it narrow and wide, unlock. The word stays in the middle, the short line runs out smoothly, and Line
      is one sharp line wherever the tracker stands, at any scale. The count is right after taking and handing in a quest, goes for the buttons and comes back, and shows in every module. As Alliance and as Horde, look at Faction.
- [ ] **Original's search box.** In each Title style: click the glass. The game's bronze box grows out of it over the whole bar, blue along its foot; the title and the buttons are gone,
      and the button at the right still folds the list. Type, press Enter: gold. Click it: blue again. Right-click it: the bar's menu. The X, Esc and an empty box close it and all is
      back. The same unlocked, with Always show buttons on, on a narrow tracker, on snow, in a fight, with animations off, and with another module chosen while it is open.
- [ ] **Border and background, on Framed.** Turn a border on, then a background, then each off again, also by only pointing at one: with either on, the line under each heading goes
      from edge to edge, a folded zone at the end sits on the bottom, and nothing is behind "Quests"; with both off it is the plain tracker again. Both trackers
      agree. Then with both on: search, minimise, scroll a long list, fold zones, unlock and resize: nothing goes past the border.
- [ ] **Framed's titles** (Title bar page, on Framed). Each Title style in each Title bar background: "Quests" is in the middle of the bar, the line joins the border at both sides
      without a gap, and the stone has no seams. Scroll with Point: the quests go under it. Open the search box: its blue line rests on the title's line. Minimise and
      open again: nothing jumps or blinks. Then with Border padding at 0 and 16, Corner radius at 0 and 14, the border off, and minimised.
- [ ] **Zone maps, their card** (Background page, in every module). Each picture shows its map also while that is off. Point at one that is off: the preview shows it, and lets go of it again. Click it: the map is on,
      its switch and its rim with it. In the preview click a zone's name (Zone headings opens), beside the name (this card) and between the quests' words (this card at the top, the effects under it); icons, words, bars and
      the badge lead where they did. Before any map is on, General has "New: zone maps" at the top: Show me opens the card, the
      cross closes it, and after either it stays away, also after a `/reload`.
- [ ] **Zone maps** (Background page, on Original and on Framed). Switch on Heading map and Quest map: each zone's map stands on its heading's line, runs on
      behind its quests and has no hard edge but the lines: between two closed zones it fills the room from line to line, at any Zone spacing. Fold and open a zone: its map goes and comes with the quests. Point at a folded zone: its map comes up. Scroll a
      long list: the maps go under the title and fade out at the foot. Search, minimise and open, group quests by zone off and on, and fold a zone in combat.
- [ ] **Backgrounds** (Background page, on Framed). It offers None, Plain dark and Charcoal; a theme its own as well. Take each, and Opacity from 100% down over dark ground, grass
      and snow: words, zone names, maps and bars still easy to read, Sunken too, and with the search box open the strip behind it is never lighter than Charcoal. A theme's own stays inside the
      rounded corners, with no seam where they meet the sides, also minimised and with Corner radius at 0 and back. Each module remembers its own. Every Background effect is still there and moves.
- [ ] **A moving background from before.** Update with one on: the tracker is Plain dark, as dark as it was, and nothing else has changed.
- [ ] **Quest timers:** take a timed quest, in every module. Its time counts down on a framed bar under its goals, and moves with the quest as zones
      fold. A timed delivery (Iverron's Antidote in Teldrassil) shows its time as soon as it is accepted. Handing it in, or letting it run out,
      removes the bar with no Lua error.
- [ ] **A timed quest out of sight:** close the tracker, close its zone, scroll it away. Its bar fades in beside the title bar, and out once the
      quest's own is in sight. A click opens what is closed, scrolls to the quest and lights it up. The arrow folds the bar to its time, also after a
      reload. With the tracker at the screen's left edge it stands on the right. In a fight it comes and goes; with a quest item on the list a click does nothing until the fight is over.
      A timer that starts then shows within a second: in a closed zone, on an untracked quest, in a fight with a quest item on the list, and with
      nothing tracked at all.
      Real values: `/dump C_QuestLog.GetQuestTimers()` holds the quest, and `/dump C_QuestLog.GetTimeAllowed(questID)` total less elapsed is its time.
      Without a timed quest: `/run` a stand-in for `CleanQuestTracker.Tracker.TimerEnds` (questID to end, total) and `.TimedQuests` (a list of
      `{ id, ends, total }`, the soonest first); a reload clears it. Seen in game 26 Dec 2026 that way, but for the right side and a fight; never yet with a real timed quest.
- [ ] **Hovering a quest** (Hover style, Quest text page), each style, with themes off and on, with a background and none: the light is behind
      the words and covers the whole quest, icon and party badge included, in the first and last quest in view too. It goes further past the quest
      the more space there is between quests, and never over the words, icon or badge of another, also on Compact; no quest moves.
      The title, the goals, the bars, the margins, the room round the icon and all else that lights up light it, without a flicker from one to the next
      or to the icon, item and party badge, which keep their own clicks and tooltips. Between two quests one or the other is lit, never both,
      and a click anywhere on them does what the title does: left opens the quest, right its menu, Shift-click links
      it. A drag that starts on a quest and ends elsewhere opens nothing. It goes when the mouse leaves, and when the
      quest is handed in or its zone folds under the mouse. After a /reload, hover a quest with an item button for the
      first time in combat: no "blocked" message. The light fades in a fight as it does outside one.
      Down the list fast, up again, and the same with the wheel under a still mouse and with a controller: a soft light on each quest at once, no outline
      (nor Lit edge's bar) and no tooltip on the way. Where it stops the outline comes a moment later, and the tooltip (untracked, or in a group). A key binding on the middle or a side mouse button still works over
      the goals; holding the right button there to turn the camera doesn't, as on the title. Zone names, the Quests bar and party badges hover as before. With
      Show quest icons off, the goals brighten with the title and go back. Creatures behind the goals: note
      whether their tooltip still shows.
- [ ] **Settings window:** after a `/reload`, opening it doesn't hold the game up, nor does the first look at each page and each line that opens. Open every page,
      also out of order: nothing is cut off (the frame round a picked picture too), no line sits on another, and the last one can be scrolled
      into view. Coming from an older version, every module looks as it did. Click through the tabs, quickly too: the thin line round the panel opens under the
      next one without a gap at its corners, sharp and nowhere missing at any UI scale, also on a screen narrower than the window, where all of it is smaller. Opening a colour closes the one that was open, and the page glides, without a jump under the mouse; a second click on the same line closes it, and no other
      click counts until the mouse has moved. Turn Show progress bars off: the lines that need it are dimmed, and each says
      under its name which switch it requires. Party badge off: its page says so once at the top, and Open goes to the switch. With large spacing the tracker in the window goes up a little, then its foot fades
      into the list under it; dragging the slider there and back, it glides without a jump.
      Pointing at a setting shades its places on the real tracker, and puts no line on the one in the window. A quest with an item button on the tracker: Position (Size & position page) says what waits
      for the end of a fight. Reset all settings (Tracker settings, General): it asks, and then all of it is as new, for good. `/cqt reset` opens the window at the same question.
- [ ] **Tracker settings** (also covered by the offline settings suite): the first tab, set apart from the modules. The window opens on it, General, every time. It opens into the panel as a module does, without a gap
      in its line; clicked to and fro with a module, nothing blinks. A press that slides off it changes nothing. With something of it unsaved it says so in blue. A long page fades at the end that has more, softly, and not at its very end. On Background roll through the pictures: Opacity
      stays under them. In Framed pick a moving one and Plain dark in turns: Intensity and Speed come and go beside it without a blink. In a theme switch Zone heading
      map off and on: the tracker in the window follows, and the slider keeps its place.
- [ ] **Rounded corners:** at several scales and with the frame anywhere on the screen, no faint line outside a corner of the border.
- [ ] **Saving** (also covered by the offline suites). Change something: the bar comes out under the window smoothly, the real tracker stays as it is. Save: it changes in one
      go, with no gap, blink or part of the old one left. The same for another module (Use ...), and in a fight with a quest item button on the tracker: nothing
      changes until the fight ends, then all of it. Change two modules that aren't in use and open a third: Save all changes keeps both and leaves the real tracker as it is; the buttons
      come and go softly, and none moves under the mouse. Change Tracker scale: the real one follows, and Discard puts it back. With something unsaved press Esc, the cross and /cqt:
      each asks, without the window blinking. Undo and Redo: with the mouse on an arrow the bar says what it does; undo all there is, and the bar stays with Redo lit, longer
      while the mouse is on it, then goes; the same after Discard, with Undo. Nothing in it moves under the mouse, and after a save there is nothing to undo. /reload with something unsaved: it is gone, and the scale is back.
- [ ] **Changing modules** with the window beside the real tracker: click through all five, slowly and quickly. Only the window's tracker changes, in one go.
- [ ] **Minimised:** with each module fold the list and open it again: the bar at the top stays exactly as tall.
- [ ] **How the settings feel** (also covered by the offline motion and settings suites). A switch, an arrow and a picture change as the
      mouse goes down; slide off before letting go and it goes back. Hold and slide along a line of colours. With the gamepad interface on, hold - or +: it goes on, and one Undo takes all of it back. Drag a slider: the
      knob stays under the mouse, catches lightly at its usual value, and a double click goes back there; drag Scale and Width too, and let go outside the window. The wheel scrolls the page, over a slider's
      track, knob and number too, and changes nothing. With the mouse on a setting the arrow keys turn it, and your character still walks with every other key; type in
      chat meanwhile. A whole drag is one Undo.
      Click a number to type one: Enter and a click elsewhere keep it, Esc doesn't.
      Click pages faster than they can come: the last one shows, alone, with nothing of the others left. Start a fight with
      a page half way in, a slider held and an arrow key down: no error, no "blocked" message, and all keys are the game's. With Animations
      Off everything is there at once. Close the window with a slider held: it keeps the value it had.
- [ ] **Searching the settings** (also covered by the offline settings suite): the box in the panel says "Search" and the open module's name, or Tracker settings.
      Type "size": the module's settings come first, then those that are the same in every module, and each can be changed there. Click another module and
      Tracker settings: the same is searched for there. Click the open module: the search ends. In Original type "background effect": the other modules' tabs say how many
      they have. Press a tab and slide off, with a line open and the page rolled: nothing has changed. Esc clears the box, then leaves it, and only the third
      closes the window. While typing, movement keys don't move your character; after a click elsewhere they do. The same with the gamepad interface on.
- [ ] **A first install:** `/run CleanQuestTrackerDB=nil ReloadUI()` (keep a copy of the saved settings first). The tracker is where Blizzard's
      is in Edit Mode and as wide as its box there, from the first moment, also with action bars at the right; move Blizzard's in Edit Mode and do it again.
- [ ] **Quests bar menu:** right-click the bar. The ticks for Show quests you don't track and Lock position and size are
      right, Settings opens the window, and left-click still folds the list.
- [ ] **Settings with a controller** (also covered by the offline suite). With the gamepad interface on, open the settings from the cog: the cursor is on the open page's
      name. Right goes to the page, Left back; hold Down: the page rolls along and the cursor stays on its line. The line under the tracker follows, A on a switch,
      an arrow, a picture and a colour changes it at once, twice in a row too, and held on a - or + it goes on. A on the search box types, B leaves it. B
      closes the window, or asks when something isn't saved, with the cursor on Keep editing; B or an answer goes back to where it was. A list of choices opens
      with the cursor in it. Closed, the D-pad is back on the tracker. Start a fight with it open, change pages with the mouse: the D-pad is the game's, no "Interface action failed"
      message, and after the fight it is the window's again.
- [ ] **Gamepad UI** (#57): turn on the gamepad interface (`/run SetCVar("InputDeviceInterfaceStyle", 1)` reloads the
      UI; 0 turns it back off). Right-click a quest, a zone heading and the Quests bar. The add-on's popup opens beside it with the
      cursor on the first entry; the D-pad moves, A picks, B closes; ticks toggle without closing; no Open quest
      details entry. Show on map and a left-click open the map on the quest's zone. Abandon asks with Cancel first,
      naming any items; Cancel and B abandon nothing. Shift-click with chat shut does nothing; with chat open it adds
      the link. Afterwards, use the gamepad interface's own menus, map and quest log: no "blocked from an action" or
      "Interface action failed" message. With the gamepad interface off, Blizzard's own menus as before.
- [ ] **Controller** (follow-up to #57), gamepad interface on, with a taint scan (`docs/agents/quirks.md`) after each
      step: hold the Shortcuts buttons (LB and RB by default) and press D-pad Up. The cursor lands on the first quest in
      view, with A, Y, X and B prompts under the tracker. Move over 10 or more quests, with and without quest icons and
      items. The list scrolls to follow, Right reaches an item and A uses it. A on a quest icon focuses the quest (again
      unfocuses it). A on a zone heading folds it and the prompt says Expand; Left and Right walk the Quests bar's icons
      in order. A on the bar folds the list and again opens it. Y opens the quest menu and B returns to the quest.
      X on a quest icon opens the map on the quest's zone. On a tracked quest without an icon, A opens the map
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
      the list holds still and catches up when combat ends; the item button works in combat. Minimise just as the fight
      begins: the list is gone at once. Open a zone just as one begins: every quest is there, and the frame has its full
      height. Turn the wheel just as one begins: the list is where it was going, with its items. With every item scrolled out of
      view when it begins, the list still scrolls in the fight; afterwards the items are back.
- [ ] **Quest items while scrolling:** with a long list, by wheel and by the bar: an item comes and goes with its quest's name, never
      after it. One cut in half at the list's edge works where it shows; clicking or pointing just past the edge does nothing.
- [ ] **Party:** in a group, the party badges show the right counts and update as members progress, also in a fight with a quest item button
      on screen, and when a member far away with Questie hands a quest in. They hold still while you or a member change zones, go
      through a loading screen or walk out of each other's sight, with nobody taking or handing in a quest. Hovering a badge or a quest's title lists you first, then the others on the quest, each with
      their goals: names with surnames in their class's colour, a thin line between, counts red to yellow to green by how far, done goals a quieter green; your
      own goals follow while it is open; with nobody else on the quest there is no card; `/cqt fakeparty 4` shows four
      without a party. On an untracked quest's title the reason stands under them. A badge is level with
      the first line of its quest's name at text sizes 10, 13 and 20, its outline equally sharp on all sides, also after scrolling, and so are
      the untracked tag and Spoken's play button beside it, with even gaps. It keeps the
      same colour whether one member or the whole party has the quest, in every badge style. With Badge label on
      Text too: the word and the number stand level in every style, and a quest's name keeps clear of them.
- [ ] **No flicker while settings change.** With a long list on screen, look at the real tracker, not the window's: turn Collapse
      completed quests (Quest list page) on and off, change the Badge style and the icons, and Undo each. No quest goes away for a moment. Drag Text
      size and Quest spacing from end to end: the knob keeps up with the hand and the tracker ends where the knob does.
- [ ] **Animations:** quests glide, zones fade and fold smoothly at each animation speed; nothing flickers. To see it, slow
      it down: `/run CleanQuestTracker.Motion.SPEEDS.snappy=3` (with Animation speed on Fast; `/reload` ends it). Fold and
      open a zone in the middle of the list, another while the first still moves, and one with the list scrolled: names,
      arrows, lines and icons stay together, no text shows through another, and the scrollbar doesn't flash.
- [ ] **Scroll bar:** with more quests than fit, choose each Scroll bar style (the page Bars) in Original and in a theme. Turn the wheel a notch, spin it fast, and drag the bar: the handle, the tube's tip and the wisp are
      where the list is at once, and the light behind the last two fades away from them, is longer the faster it went and is soon gone, both ways. It lights up under the mouse and while held, also when the hand leaves it.
      With Animation speed Off no light follows. The bar is sharp and nothing of it lies over the quests.
- [ ] **Edit Mode taint:** open and close Edit Mode, then use a quest item and the world map. No "blocked action" or
      taint errors (turn on Lua errors with `/console scriptErrors 1`).

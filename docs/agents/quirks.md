# Quirks learned the hard way

Each entry says what, then why. The short "Never" list is in `AGENTS.md`; this is the detail.

## Quest list and Blizzard's tracker
- **Never touch Blizzard's tracker.** Replacing its methods or using ObjectiveTrackerManager's pools, template cache,
  `g_questPOIButtonPool`, `CanShowPOIs` or EventRegistry triggers taints it ("tainted by ..." errors through Edit
  Mode). We use our own pools and per-instance overrides and hide the native tracker with `RegisterStateDriver`.
- **Quest icons are independent of the world map.** Show quest icons saves `showFocusIcons` (on by default).
  Use `T.PoiShown()` for visibility and `T.PoiSize()` for size. Leave the game's `questPOI` setting alone.
  With icons on, `poiIndent` measures from the list's left edge to the icon. With icons off, `indent` measures
  from the zone name to the title.
- **Quest item buttons are secure.** No layout moves while they are on screen in combat; catch up on
  `PLAYER_REGEN_ENABLED`. They must be registered for both `AnyUp` and `AnyDown`: the client fires a secure action
  on whichever half the `ActionButtonUseKeyDown` CVar picks (down by default), so `AnyUp` alone does nothing.
  Each quest keeps its button for as long as it is on the list, cut off by the list's view like its words. Placed only once a
  scroll had ended, and only when wholly in view, they popped in up to half a second late. As a fight starts those less than
  half in view are let go (`T.KeepSeenItems`), or an item nobody sees would hold the list still.
- **Which quests can be done in a zone** comes from `C_QuestLog.GetQuestsOnMap(map)` for the zone's own map, whichever map is open and with its
  Quest Objectives off too (checked 26 Dec 2026). It also names places just over the border (`C_Map.GetMapInfoAtPosition` says whose they are), and
  for some dungeons, not all, a quest's place is the door. Inside a dungeon it has nothing. A quest has one place at a time: its goal's, then the
  hand-in's. The places come from the server, a moment late: `QUEST_POI_UPDATE` (`Tracker/TrackerHere.lua`).
  Its border is rough: of 5,519 hand-ins asked in the game (28 Dec 2026) it gave about 200 to the zone next door, most in Thunder Bluff and Darnassus, so all on
  a city's own map counts as in the city (of about 1,090 hand-ins there, 10 are really outside).
  Sven's camp in Duskwood is in Westfall to the game, asked on either map (1 Jan 2027), so "Also here" leaves a quest under its own zone when that is within 200 yards of its place.
- **Scale animations stretch on a moving row.** Blizzard's check-mark flash on an objective line scales the check and
  a glow; if the row moves while it plays, the game draws them stretched and oversized. So a quest that moves as it
  completes (finished quests sorted to the top or bottom) folds to its title at once and only glides (`moves` in
  `M:QCObjectives` and `M:QCQuest`).
- **Never move rows with a Translation animation.** While the frame's height changes in the same moment, the game draws
  some texts away from their row (zone names flew up over the rows above, seen 24 Dec 2026 by setting
  `CleanQuestTracker.Motion.SPEEDS.snappy = 3` in game), and a scaled child (the quest icon) moves by its own scale, so it
  leaves its title. `Tracker/TrackerMotion.lua` moves the rows themselves: it eases the gap above a row. What a row
  slides off (a zone's quests, a new goal) stays unseen until it is uncovered.
- **Redraws:** quest events alone are not enough. The watcher in `Tracker/TrackerWatch.lua` (including
  `QUEST_WATCH_UPDATE`) plus a once-a-second check keep the list current. Don't "optimise" either away
  without proving the list still updates.
- **Most quest events change nothing**: opening the quest log, a coin or a party member's kill sends several, and a full
  redraw is thousands of calls. So an event only looks (`T.CheckQuests`), a change to the list lays it out again and
  draws the quests that changed (`T.MarkChanged`), and only settings, sizes and searching draw everything
  (`T.MarkDirty`; a slider no row is drawn from is marked `light` in `UI/OptionsPages.lua` and only lays the list out). What a look compares is in `Tracker/TrackerWatch.lua`: **anything new that a quest's row shows must
  be read there too**, or the row won't follow it (`tests/test_redraws.lua`). The list's height eases frame by frame, so
  its `OnSizeChanged` must not redraw at the same width.
- **The game's quest log is slow to open**: `QuestMapFrame_OpenToQuestDetails` shows the map and builds the whole quest
  log more than once, all in the click's frame, and every add-on with a hook there runs each time. With Clean Quest Log
  on, its window then takes over. So `T.ShowOnMap` asks that add-on first (`CleanQuestLog.OpenQuest`), which also
  keeps the game's map free of our taint. `/cqttest click` measures it.
- **Quest timers have two sources.** `C_QuestLog.GetTimeAllowed` gives a quest's total and elapsed time;
  `C_QuestLog.GetQuestTimers` lists what is running, and is what WoW Forever's own Quest Timers box shows. That box sits
  on Blizzard's tracker and is hidden with it (Blizzard's timer bars are off in Forever). A quest that is only a
  delivery counts as finished the moment it is accepted, so "not for finished quests" hides its timer
  (`Tracker/TrackerTimers.lua`). There is no event for a timer: Blizzard's box rereads the list on QUEST_LOG_UPDATE and PLAYER_ENTERING_WORLD.
  We reread both sources each second, whatever the list is doing (`F.CheckTimers`), and the list's time goes before the quest's own.
- **Colouring a texture undoes its `SetAlpha`** (seen in game 2026-12-26): a gradient or a colour carries its own alpha, so one set before is gone
  at the next painting. Put it in the colour, or hide the texture (`PaintFill`, `UI/FrameTimer.lua`). The offline renderer doesn't show this.
- **New watches go to the front of the watch list** (checked in game 2026-11-20): `C_QuestLog.AddQuestWatch` puts the
  quest at index 1, so the newest tracked quest is first, and re-adding a list in its old order reverses it (re-add
  from last to first to restore it). The game can drop a quest and re-add it, so `Rank` in `Tracker/Tracker.lua` keeps
  each quest's place (saved per character in `db.questOrder`) instead of trusting the raw watch index.
- **The current zone is read on zone events only** (`T.ReadWhere`), not on every redraw, so a redraw for any other
  reason can't re-sort zones. Caves and buildings can report their own zone name; the zone-level map (climbing
  `C_Map` parents) still names the outer zone.
- **Inside a dungeon the zone's name follows the ground.** `GetRealZoneText` and `GetZoneText` come from the area you stand on, and a dungeon's
  map can hold ground of another area or of none: The Shaper's Terrace (map 3001) has a leftover "Excavation Site - Bael Modan" with no
  parent beside its own area, the likely reason the tracker lost it in parts of the dungeon (1 Jan 2027; the fix works in game). `GetInstanceInfo` says the same everywhere inside, so
  `T.ReadWhere` asks it first. Its name is the Map table's, which differs from the quest log's (AreaTable) for 18 of 54 in some language:
  those are in `INSTANCE_AREAS` (`Tracker/TrackerZones.lua`).
- **Zone identity and translation.** In Forever, [GetLocale](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/LocaleDocumentation.lua)
  supplies the text locale. [QuestInfo](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua)
  supplies a heading string. In Forever, area headers observed in game use `headerSortKey = 0x40000000 + areaID`
  (including City of Dalaran, 1073758368 for area 16544). The encoding is undocumented. Only accept positive
  IDs that match the heading through the bundled area or map names. The quest destination can differ from its heading.
  Keep the log group and use Q.ZoneKey for identity, Q.ZoneLabel for display.
  Schema 7 uses `zone:<area ID>`, negative IDs for QuestSort, zero for Other and the original text for unknown or
  ambiguous headings. Rebuild the display lookup once per log scan from the headers themselves, even when
  a folded header has no visible quest rows. The [Blackmaw Hold dungeon](https://foreverdb.wiki/dungeon/16554-blackmaw-hold/)
  is area 16554. If IDs conflict or are missing, use only a translation all candidates share.
  The localized map and area spellings can differ, even on the same client.
- **Refreshing the bundled names.** The Update zone names workflow checks the live Forever build daily
  at 05:23 UTC. Run it manually on main with the dry run option to test without publishing. Locally,
  `python tools/zone_names.py` regenerates `Core/ZoneNames.lua` from Blizzard's AreaTable, UiMap,
  UiMapAssignment, QuestSort and GlobalStrings on [Wago](https://wago.tools/db2/). Use `--build 1.60.1.71542`
  to select a specific build in a matching checkout. The add-on makes no downloads.
  Keep `tools/forever-1.60.1.71542-areas.txt` fixed. It lists all AreaTable IDs from the first supported
  build, sorted numerically. We include mapped areas, known starting areas and instances, and every new
  area ID outside this snapshot, including unmapped subzones. Identical name sets share a single key.
  Review changed aliases and saved keys on the automated PR. GitHub may ask for approval to run PR checks.
  Public repositories can have schedules disabled after 60 days without activity. Re-enable the workflow
  from Actions if necessary.

## Gamepad UI (GitHub #57)
- **With WoW Forever's gamepad interface on, Blizzard's menus, dialogs, map and chat opened from add-on code taint
  it**, and the game then blocks the gamepad interface's own actions ("blocked from an action", "Interface action
  failed because of an AddOn"). Seen in game 2026-12: `MenuUtil.CreateContextMenu`, `StaticPopup_Show` (through
  `QuestMapQuestOptions_AbandonQuest`), `QuestMapFrame_OpenToQuestDetails` and `ToggleWorldMap`,
  `ChatFrameUtil.OpenChat`, and the POI button's own `GetQuestClassification` (`QuestCache:Get` keeps an entry the
  add-on created). While `Q.GamepadUI()` is true, go through `F.OpenMenu`, `F.Confirm`, `T.ShowOnMap` and
  `T.LinkQuest`; POI buttons override `GetQuestClassification` per instance in every mode.
- **Clean routes:** `GamepadMode.FrameControlsManager:HandlePopupShown(frame)` and `HandlePopupHide(frame)` (the D-pad
  moves between the frame's buttons, A clicks, B presses its `CloseButton`; the cursor starts on the frame's first
  child, so create the first row before the close button), and `C_QuestLog.SetSelectedQuest` then
  `C_Map.OpenWorldMap(mapID)` (the map opens on the zone with the quest selected; it can't open the details page, and
  not in combat).
- **Reaching the tracker (`UI/FrameGamepad.lua`):** the Shortcuts bar's D-pad Up runs
  `FrameControlsManager:FrameShown(ObjectiveTrackerFrame)` only while Blizzard's tracker is shown. The add-on hooks
  `PostClick` on both `ShortcutsActionBar.Left.ActionButton2` and `.Right.ActionButton2` and acts on the down half when
  the button is `bar.dpadTopButton` (swapping the bar's sides re-sets `OnClick`, which would drop an `OnClick` hook).
  Calls Blizzard wraps for add-ons, out of combat only: `FrameShown`, `FrameHidden`,
  `SmartNavigation:SetTargetButtonForFrame` and `RefreshButtonGroups`, and the `SmartNavigation_*` setters with a frame
  or `true` (never a function: it would run tainted inside secure code). Never `FrameControlsManager:FocusFrame`,
  `SmartNavigation:SelectButton` (refuses add-on code), nor the lowercase `smartNavigation*` keys or `buttonContext` set
  directly. The frame's callbacks (`OnSmartNavFocus`, `SmartNavigationCloseHandler`, `SmartNavigationOnSelect`,
  `FocusGamepad`, `UnfocusGamepad`) and a button's `OnSmartNavClick` are called through `securecallfunction`, so their
  taint stays inside. Y and X come through the frame's own `OnGamePadButtonDown`, not Blizzard's prompted bindings (they
  push a binding set). **`EnableGamePadButton(true)` alone swallows every pad press, the D-pad and A and B included**,
  and the handler's return value is ignored: turn on `SetPropagateKeyboardInput(true)` with it, and set it false inside
  the handler (before acting) to keep a press. `FrameShown` does nothing for a frame the manager still holds (the player
  moved on with the shoulder buttons instead of B): `FrameHidden` it first. Blizzard's wrappers refuse add-on calls by
  `C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)`, not `InCombatLockdown`;
  `ADDON_RESTRICTION_STATE_CHANGED` (Combat, Activating) fires before that is enforced, so the tracker is given back
  then (and on `PLAYER_REGEN_DISABLED`, before the lockdown, should it not come). The cursor: `SetActiveFrame` clears
  it, selects the panel's last button (or its target) itself, firing `SmartNavigationOnSelect`, and only then calls
  `OnSmartNavFocus`; `FocusGamepad` comes last. So note the cursor only while focused, and place it in `OnSmartNavFocus`
  yourself. The gamepad UI only scrolls a list while searching for a neighbour, so the D-pad jumps are set row to row
  (and left to right along the Quests bar) and the list scrolls to the selected quest itself (`F.ScrollIntoView`).
- **"Interface action failed because of an AddOn" in chat as a fight starts or goes on:** the cursor (`SmartNavigation`) hooks
  `CreateFrame`, and for each frame made inside a panel it remembers it looks the whole panel over again
  (`RefreshButtonGroups`), which is refused for add-on code in combat. `FrameHidden` doesn't make it forget the panel:
  call the wrapped `SmartNavigation:RemovePanelInfo(frame)` right after it (`GiveBack` in `UI/FrameGamepad.lua`). It also
  hooks a panel's `OnHide` for good with a call that is refused in combat, so hiding the tracker itself in a fight, after it
  was reached with the D-pad once, can still print the line.
- **The settings window (`UI/OptionsGamepad.lua`)** is never handed over itself: that looking over would hold the game up for every
  row a page makes, and the game would hook scripts on frames made with `O.CreateFrame`, whose `SetScript` and `HookScript` are the
  add-on's. The manager gets a plain frame (`pad`) that is never hidden, with one plain button that lies on whatever the
  cursor is on; the D-pad and A come through `pad`'s own `OnGamePadButtonDown`. What it can stop at is all that goes through `M.Watch`
  (so `M.Press`, `D.Pick`, `D.Button`), so new settings are reached by themselves. Something else gets `M.Stop(frame)`; a cover that
  takes the mouse gets `M.Cover(frame, cover)`, a part that cuts off what is on it `M.Area(frame)`.
- **The Shortcuts bar** shows while both *target* modifiers are held (`GAMEPADLEFTTARGETMODIFIER` and
  `GAMEPADRIGHTTARGETMODIFIER`, in binding context `GamepadModeInGameCore`). On this client's defaults those are the
  shoulder buttons, LB and RB; the triggers (LT and RT) are the other modifiers and bring up the crossbar. Only while
  `InputBindingManager:IsOnlyCoreBindingSetActive()`: with chat open (or any frame that pushed a binding set) holding
  them does nothing. `GetBindingAction(key)` without a context returns "" for these.
- **Testing it:** the interface style is the CVar `InputDeviceInterfaceStyle` (1 gamepad, 0 keyboard); changing it
  reloads the UI. A taint check: `issecurevariable` over the string keys of `GamepadMode.FrameControlsManager` and
  `GamepadSharedUtility.InputBindingManager` (numeric keys always report secure). `/run` lines over 255 characters
  fail silently. `GAME_PAD_BUTTON_DOWN` is not an event on this client; a frame with `EnableGamePadButton` sees
  presses (see above). With the gamepad interface on, the first line typed after Enter opens chat is often lost.

## The game's colour wheel (`ColorPickerFrame`)
- Read in Blizzard's code (Dec 2026): it calls `swatchFunc` as it opens, with the colour it was given a hair off for rounding,
  so a first call is no pick (`O.OpenWheel` in `UI/Options.lua`). Esc and a click anywhere beside it count as Cancel. It is
  one of the game's own dialogs, so not while `Q.GamepadUI()` is true.

## Secrets and party data
- **Secret values exist on this client.** Guard reads with `Q.Readable` or `issecretvalue`; wrap risky API calls in
  `pcall`.
- **The game most likely knows only the quests of members near you.** `C_QuestLog.IsUnitOnQuest(unit, questID)` says no of one far away as it
  does of one who isn't on it, so its no counts only once it has
  held for 3 seconds with them in sight (`UnitIsVisible`); otherwise the last
  known answer stays, or Questie's news (`OnQuest`, `Tracker/Party.lua`). Not proven on Forever: `/cqt party` with somebody in another zone tells.
  The old `IsUnitOnQuest(logIndex, unit)` doesn't exist on Forever.
- **Questie means to close its insides to other add-ons** (its pull request 8459, open on 31 Dec 2026) and answer who is on a quest through
  `Questie.API.GetPartyQuestProgress(questID)`: nil before it is ready, else members' goals by name. We ask that first when it is there. The
  hooks in `P.HookQuestie` go with its insides; then the look once a second finds the news.
- **Characters have surnames.** `UnitName(unit)` gives the first name and the surname as two values (no realm); `GetUnitName(unit, true)` gives
  "First Last", which is also how Questie files its party data. Two members can share a first name, so match on the full one.
- **Questie takes a member's quest away inside itself** (`QuestieComms.lua`, 12.23): only `QuestieComms.data:RemoveQuestFromPlayer` can be hooked for
  it, not the methods that receive its messages. Without that the party number stayed until the next look once a second, or the end of a fight.

## Loading and saved settings
- **`/reload` loads new files too,** Lua named in the `.toc` and pictures alike (seen with `.tga` on 24 Dec 2026). If one is missing or a
  bright green box, restart the game.
- **`Q.SCHEMA`** must be bumped whenever a saved value changes meaning, with a migration that keeps the player's
  layout. A player who changes nothing must see the same tracker as before.
- **The `.toc` is the load order.** CI fails if a Lua or XML file is missing from it or it lists one that doesn't exist.

## Textures and fonts
- **Small pictures are TGAs, large ones BLPs.** The game keeps a TGA in memory as it is, 4 bytes a pixel; a BLP compressed the way the
  game's own art is takes 1, or half of one with nothing see-through, on disk and in memory. From 128 x 128 pixels up `tools/pictures.py`
  writes BLPs; under that a picture's edges matter more than its few KB, so it stays exact, and so do the quest icons. Name a picture in Lua
  without its ending. (Seen loading in this client on 25 Dec 2026, DXT5 and DXT1, after a `/reload`.)
- **The game's calls are cheap, our Lua isn't.** Moving, colouring or cutting a texture costs about 0.0002 ms a call (25 Dec 2026), so saving a
  few is worth nothing if it takes a table and four comparisons to do it. What costs is work done again for every piece on every frame.
- TGAs: 32-bit, stored bottom-up (descriptor 8). Pictures are white with alpha so the game can tint them. In colours of their own:
  the themes' light and lines (`Media/Theme*`, by `tools/theme_art.py`), some of the effects' (`Media/Fx*`, by `tools/effects_art.py`), the title bar's icons and backgrounds (`Media/Title*`, by `tools/title_icons.py` and `tools/title_bars.py`; what Original's titles are made of, by `tools/title_styles.py`) and the ground behind the settings window's tracker (`Media/Scene`, by `tools/scene.py`); their docstrings say which are white.
- **A frame that clips its children (`SetClipsChildren`) is drawn as one, at its own level,** whatever the levels of what is in
  it. A picture on a sibling of the same level hid all of the settings window's tracker: give the clipping frame the higher level.
- **The pictures in the themes' title bars are the game's own files, used by number** (`UI/FrameTheme.lua`): cropped with
  `SetTexCoord`, tinted with `SetDesaturation` and `SetVertexColor`, which can only darken (it stops at 1). Our repo holds no copy, only a blur of each, 64 x 8 pixels, for the frosted glass (`tools/title_bars.py`).
- **To colour a picture that is dark itself** (the stone of Original's titles, `UI/FrameTitle.lua`), lay it over itself with `ADD`: each copy adds what a tint can't, over 1.
- **A zone's map comes in 12 files of 256 pixels** (`C_Map.GetMapArtLayerTextures`; the map is 1002 x 668 of that), blank parchment under
  names and all. What was explored is more files over it (`C_MapExplorationInfo.GetExploredMapTextures`), whose last column and row are cut
  to the next power of two, and which lap over each other. So a half see-through map shows the parchment through the explored part, which
  takes the colours and names off it: explored parts are drawn more solid, and darker by as much (`Solidity` in `UI/FrameMap.lua`). Cities have
  no such parts. The outer 24 pixels are torn paper. A few parts are marked `isDrawOnTopLayer`: Blizzard's map draws those over the rest.
- **Zones differ in how light their map is,** from 0.33 to 0.64, so each has its own numbers in `Core/ZoneArt.lua`. A vertex colour can only
  darken: a map that has to be lighter than it is gets a second, added layer (`SetBlendMode("ADD")`).
- **A line thinner than two screen pixels blurs or vanishes at some scales.** The line under a theme's title is drawn in the middle of a
  taller picture whose height is an odd number of screen pixels (`Crisp` in `UI/FrameTheme.lua`). Measured in the
  game's own screenshots (28 Dec 2026, 80 places a fortieth of a pixel apart, at seven scales): snapped, a line of one pixel or 1.25 is missing at some of
  them. With `SetSnapToPixelGrid(false)` one pixel is one row of them everywhere (the line in `Tracker/TrackerHere.lua`).
- **`SetSnapToPixelGrid(true)` didn't put the themes' lines on whole pixels** (25 Dec 2026, textures with masks): the client drew each where
  its row fell, so the same line was one row thick under one zone and two under the next. A line on a row is therefore a whole number
  of screen pixels high and has the same colour all the way down (`PlaceLine`): that covers as many rows of them wherever it lies.
- **A gradient is vertex colour, so it stays on a texture:** a texture that a theme shades with `SetGradient` and
  the plain tracker paints flat needs `SetVertexColor(1, 1, 1, 1)` in between (`Paint.Flat` does).
- **What is drawn again and again goes through `Core/Paint.lua`,** which remembers on the texture what was said last and tells the game only
  what is new. The panel, its border, the title and the bars are gone over on every frame that the list's height eases; said in full each time,
  that was 400 to 700 calls a frame. A texture painted there is painted there only: a `Hide` or `SetPoint` beside it is forgotten.
- **Don't count on an animation on a hidden texture:** Blizzard stops and restarts its own on hiding, so ours may stand
  still there and never finish. Give the group to a shown frame, aim it with `SetTarget`, and make the texture unlit
  instead.
- **A picture scrolls by `TextureCoordTranslation`,** whose offset is added to the texture coordinates: 1 across moves what
  you see one whole picture left, 1 down moves it up. It only wraps with `SetTexture(file, "REPEAT", "REPEAT")` and only
  loops without a jump by whole pictures. Nothing of ours does since the moving backgrounds went (27 Dec 2026; the last code is in git at 39f87da).
- **Make that animation in XML, not Lua.** `CreateAnimation("TextureCoordTranslation")` gives a bare animation without
  `SetOffset` on this client (found in game by another add-on's author; Blizzard only makes them in XML too).
- **The effects are drawn from a moment, not animated** (`UI/FrameEffects.lua`, `UI/FrameFocus.lua`): each is a function of the time that
  says where its pictures are, so any moment can be drawn by itself (the settings' pictures), and
  a frame only sets what changed. What turns or bends is one picture with its corners moved (`SetVertexOffset`), whose anchor stays put.
- **Two see-through pictures fading into each other flicker:** half of each is darker or lighter than either. A film's next frame comes in
  over the last one, which stays solid until it is covered (`Canvas:Film`).
- **A texture takes three masks. A fourth is an error,** which the game doesn't show, and whatever was being drawn stops there: Windmill after
  Distant thunder left the settings page half updated. `tests/wow.lua` counts them, and E4d in `test_effects.lua` puts every effect after every
  other. A mask works on textures of other frames too.
- **A frame on a parent with no point yet has no size,** so what is worked out from its size as it is made comes to nothing. Give a grid its
  place before filling it: the Effects tab's pictures were blank until then.
- **A light that fades is one picture (`FxRamp`), not steps:** eight bands of the same colour showed as stripes.
- **`GetPlayerFacing` is nil in dungeons and raids.** The compass sways by itself there.
- **A mask hides what is outside it only with `CLAMPTOBLACKADDITIVE`** for both wraps, and there is no sign that masks
  can be sliced, so the panel's rounded pictures are seven pieces with a circle on each corner.
- **A colour table's `reverse` needs a `reverse` of its own.** Blizzard's lines swap to `reverse` when the mouse arrives
  and again when it leaves (`Q.Color` links the two).
- **The list's scroll frame cuts off what goes past it,** and the light round a focused icon goes further than the list. So the scroll frame does
  too: at the left out to the border, or 14 units with nothing round the tracker (`F.PlaceList`), and there also over the first row and under the
  last while no row is at that end (`PlaceView`). Where the list itself shows is `view`: go by that (`F.ViewBounds`), not by the scroll frame. **Never give that scroll frame `SetHitRectInsets`:** in the game the light then ended just there
  (26 Dec 2026; gone once it was taken away), however far out the frame went. The mouse wheel has a frame of its own (`wheel`). On the right the list stops
  `F.LIST_GAP` before the clip, which is all the room there is behind a quest (`Tracker/TrackerHover.lua`).
- **Quest icon art.** Blizzard's style (`game`) is the game's own icon (atlas names read from the POI button template in game:
  disc `UI-QuestPoi-QuestNumber`, `-SuperTracked` when focused; dots `Quest-In-Progress-Icon-yellow`, `-Brown` on a
  lit icon; "?" `UI-QuestIcon-TurnIn-Normal`; glows `UI-QuestPoi-OuterGlow` and `-InnerGlow`). Measured on the
  template: button 20 units (the visible ring), disc and glyph art 32, glow 64. The game's own dots sit a little high
  in their disc, and its 32-texel art was too coarse to be sharp in our styles, so Clean (`button`) and Glyph only use
  our own art (`Media/PoiIcons`, four cells: ring, dots, focused dots, "?"; `PoiMarks`, the same but bigger, for marks with a ring round them), drawn from exact shapes by
  `tools/poi_icons.py` in the same 32-unit square and centred to a fraction of a texel. Its "?" is traced from the
  game's own (read texel by texel in game) so it keeps the game's look; the user rejected a monoline "?" and the
  game font's "?". (The minimap's own ring, `MiniMap-TrackingBorder`, was tried first: its gold sits off-centre with a
  dark shadow baked in below and right, which showed outside the ring.) Untracked quests use the same art with
  `SetDesaturated(true)` and the Untracked quests colour. The focused dots' cell is white, because a vertex colour can
  only darken: `LIT`, `GLYPH_DOTS` and `LitTint` colour it. The untracked dot (a ring with a dot in it), the chip's round
  ends and the Eye marker's glyph are drawn by the same script. No dark outline on our blue pieces: the user
  rejected a black-edged dot and then a light-rimmed one.
- **Ask for an atlas by its plain name when it has one.** The files also list versions of it (`-c60`, Forever's own, and `-2x`), but the game picks one itself and says it doesn't
  know those names: `common-search-border-left` gives file 8086476, `common-search-border-left-c60` gives nothing (asked in game, 28 Dec 2026). Ask the game before you build on a name from a
  list: `/run print(C_Texture.GetAtlasInfo("name"))`. Some art has only the `-c60` name, as `Talents-Background-c60` in Blizzard's own code.
- **SetAtlas keeps an earlier SetTexCoord** on a texture that showed part of a file before, so a reused texture
  switched back to an atlas showed a blank crop. Reset the coordinates first (`Atlas` in `Tracker/TrackerIcons.lua`).
- **Small art is soft unless pixel-snapped.** This client doesn't snap textures to the screen's pixel grid
  (`IsSnappingToPixelGrid()` is false on the POI button's art), and a unit is rarely a whole number of pixels, so a
  32-texel atlas drawn at an in-between size or place looks blurred, with a faint fringe on one side. Our icon art,
  dots and chip are sized in whole screen pixels (`T.SnapToPixels`) and use `SetSnapToPixelGrid(true)` with
  `SetTexelSnappingBias(0)` (a bias of 1 snaps texels too, which looks blocky). Textures have no mipmaps, so draw
  them at no less than about half their texel size (PoiDot is 24 texels for a 16-pixel dot on a 4K screen), or edges go jagged.
- **A thin outline round a curve** stays one pixel at any size only as a disc with a disc-shaped hole masked out of
  it (the chip's ends: `PoiPill` masked by `PoiPillHole`, whose solid edges reach the texture's border so `CLAMP`
  keeps everything outside the hole visible). A ring drawn into one texture thins or thickens with the UI scale.
- **Hiding the game's POI art** on our own pooled buttons: set alpha 0 on each of the button's regions and child
  frames (not the button itself, and no `SetIgnoreParentAlpha`), so our art, a child frame, still fades with its row
  and the list. Redone after every restyle (a hook on the button's own `UpdateButtonStyle`: focusing another quest
  restyles the old one without a redraw), hover, press and add animation, and set both ways on every redraw since
  the pool reuses buttons. Each part's own alpha is saved and given back, and a button never hidden is never touched,
  so Blizzard's style is exactly the game's. Never touch the shared POI mixin.
- Round shapes use circle masks or nine-slice. Overlapping see-through pieces stack visibly, so use solid premixed
  colours.
- The game font (Friz) has no bold, and the OUTLINE flag adds a dark edge. Fake bold with a same-colour shadow
  offset by 1px.
- `tools/img.py` is a pure-Python TGA/PNG writer (no PIL), for the small pictures; `tools/pictures.py` writes the large ones.

## Look and settings window
Modern WoW Forever: warm charcoal and bronze. The settings window is nearly neutral, with gold (`C.gold`) only for what is chosen, and
one thin quiet line round the panel, the same with every module (`UI/OptionsShelf.lua`; `docs/decisions/settings.md`, A calmer window). Its own words have no
shadow; those of the tracker, on it and in the pictures, have the game's (`D.TrackerText`). They come in four sizes only: 20, 16.5, 14.5 and 13
(S33 in `tests/test_settings.lua` holds them to it). Style reference: EllesmereUI's Forever theme (`STYLE` table in
`AddOns\EllesmereUI\EllesmereUI.lua`).
- **A plain left click takes the keyboard from every edit box** but the one clicked, as the button goes down (Blizzard's
  `ClearCurrentKeyboardFocus`), before the `OnClick` of what was clicked. So a list that hides in `OnEditFocusLost`
  swallows the click on its rows: hide it there only when the mouse isn't on it (`UI/OptionsSearch.lua`).
- **A scroll frame's own range can be a frame late** after its child's height changes. To open a page and scroll it at once,
  work the range out from the two heights (`ScrollRange` in `UI/Frame.lua`; the settings pages roll themselves, `O.NewPage`).
- **`SetPropagateKeyboardInput` is barred in combat** (found for Clean Quest Log, Dec 2026). So a frame that listens to keys and
  passes on the ones it doesn't want must stop listening (`EnableKeyboard(false)`) as combat starts, on `PLAYER_REGEN_DISABLED`,
  while `InCombatLockdown()` is still false (`Listen` in `UI/Options.lua`).
- **A frame isn't told when the mouse leaves by way of something on it:** its `OnLeave` comes as the mouse goes to the button or menu over it, while `IsMouseOver` is
  still true, and no more after that. The title bar looks for itself while its buttons are up (`onBar` in `UI/Frame.lua`).
- **A quest's place for the mouse is larger than its row** (`SetHitRectInsets` in `T.FitMouse`, `Tracker/TrackerHover.lua`), so don't go by the row's
  own edges for it. With an item button on it the row is protected: set it only where rows are moved (`T.Update`).
- **`IsMouseOver` doesn't know of `SetHitRectInsets`:** a button whose place for the mouse is larger than it looks has to give it the
  same offsets (`M.Reach` and `M.Over` in `UI/OptionsMotion.lua`).
- **`OnTextChanged` comes with the next picture** after `SetText`, and for a hidden box only once it shows again. So whatever goes by an emptied search is told
  at once (`Put` in `UI/OptionsSearch.lua`), and the game's own telling of the same text, a picture later, is let go by (`told`): else it counts as new
  typing. The offline window's boxes are as late as the game's.
- **The game has a few menu frames and uses them again:** one kept from `F.OpenMenu` can be another button's by now. Ask it (`menu:GetOwnerRegion()`).
- **`SetClipsChildren` clips only what is in child frames,** not the frame's own textures and words.
- **How the settings window moves (`UI/OptionsMotion.lua`): one clock, and one mover for each thing.** What comes, goes or changes places among lines
  goes through `M.Rows`: a line that would pass through another goes first and comes back in its place. Two of something that take each other's place
  (`M.Turn`, the two of `Pair` in `UI/OptionsSample.lua`): the old one stays solid until the new one covers it, never both half seen. What stands on
  screen while something is held (`M.taken`) stops where it is. Closed, all of it arrives and nothing sets off (`M.Awake`). Don't add a timer, an
  `AnimationGroup` or an `OnUpdate` of your own for a move: two of them at once is what flickered.
- **A line of a page is made when it comes into view** (`item.there`), the rest one thing a picture while nothing goes on (`Ahead` in `O.NewPage`). So `row.frame`
  and `row.tiles` may not be there yet: `page:Bring(id)` has it in view first. A line out of view isn't kept up to date; it is brought up to date as it comes back.
- **What the settings window changes is a draft (`Core/Draft.lua`):** `Q.db` and the look are exchanged while something of the window's runs (`Q.InDraft`), and back
  after it. A handler set with the game's own `CreateFrame`, a timer or a callback of the game's that isn't wrapped in `O.Own` runs outside it, and would change
  the saved settings. What does something to the real tracker from the window goes through `Q.InSaved` (`Q.Apply` does by itself).
- **A change that can't be drawn yet** (a fight with an item button, a slider being dragged) leaves the tracker in the look it was drawn in. Whatever paints
  a part of it meanwhile goes through `Q.InDrawnLook` (`Core/Themes.lua`), or that part alone is in the new one.

## The game's 3D scenes (`ModelScene`, Dec 2026, from Blizzard's code; not all seen in the game yet)
- A positive camera pitch looks down. An actor's position is taken times its scale. `Project3DPointTo2D` answers from the scene's lower left corner, in pixels: divide by the scene's effective scale. It can answer nothing.
- What the camera's field of view spans is written nowhere: `Aim` in `UI/MessengerCast.lua` measures it.
- **A model loads only while its scene is on screen** (seen 28 Dec 2026: the messenger's words came without the owl). Show the scene with its own alpha at 0, wait for `IsLoaded`, then show it.
- Some models (the owl, 4225490) take neither the scene's light nor its fog: `SetDesaturation` is all that changes their colour, and it leaves their ribbons. `SetParticleOverrideScale` doesn't reach ribbons either.
- `SetModelByFileID` shows only models that have their colours in them; a creature that chooses its colours needs its display number.

## Windows and shell
- Heredocs mangle backslashes in Lua paths (`\\`): write Python edit scripts to a file first.
- Windows refuses to rename or delete a folder this session (or the app) is using.
- No `luac` is installed: `tools/check_lua.py` compiles with the `lupa` package's Lua 5.1. It cannot catch runtime errors.
- A folder named `undefined` can appear in the project root (a tool writing to an unset path). It is gitignored and
  safe to ignore; don't read it.

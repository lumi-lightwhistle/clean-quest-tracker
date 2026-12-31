# Decisions: the settings window

## A calmer window (30 Dec 2026)
Asked for: the window without another layout, "less visually overwhelming", less like "AI slop and something a bit more professional and understandable", "not overstimulating". Three versions as
pictures; of the recommended one they liked nearly all, but not the game's own sliders ("I'd rather just keep kind of what we have currently with regards to sliders"), and very much the
tinted group names. Then polished, reviewed by somebody else twice, and picked: "Build it".

- **One thin quiet line** round the panel and the open tab, the same with every module, in place of a glowing rim in each one's colours. A tab's picture fills it and is dimmed until it is open.
  Under its name stands only what is worth knowing: In use, 2 not saved, 3 found. "Your settings" on five tabs said nothing.
- **Cards have no outline, corners are small, and the window's own words no shadow.** What the tracker draws, on it and in the pictures, is as it is in the game.
- **What says what some settings are about is tan** (Text, Colours, Zone maps, and the names of the groups in the list), so it is told from the settings at a glance. Gold is still only for
  what is chosen; a switch that is on is a duller gold, since there can be many of them.
- **The list of pages is "Parts of the tracker" and "Whole tracker"** (it was Look and Quests): Title bar, Zone headings, Quest text, Quest icons, Bars, Party badge, from the tracker's top down;
  and Background, Border, Colours, Sizes & spacing. Asked for: "making the bottom left like nav bar a bit more ... understandable". The open page has a gold edge, a whole row lights under
  the mouse, and the blue dot is on every page that has what isn't saved, not only on the one it belongs to.
- **The colours were gone over once more** ("an impeccable review on all of the colors", 30 Dec 2026; "Build and copy"): lines are white at 7% (`D.LINE`), so they show on the warm pages and on the
  blue ones of Tracker settings, where brown ones nearly vanished; buttons, boxes and their edges are neutral; cards a step lighter; group names more bronze, away from the page names; names a
  step under titles. **On a tab gold is only the open one:** In use and "3 found" are off-white.
- **The backgrounds have three steps** ("make things stand out, and like the tracker settings area different, but ... still readable and distinct", 30 Dec 2026): the header, the preview's side and the list
  are one lighter panel (`C.panel`), the page is darker (`C.page`), the cards lighter (`C.card`). Tracker settings has the same three in slate blue (`C.tracker`, `C.trackerPage`, `C.trackerCard`). All
  text keeps 5:1 or more. A stronger blue was tried and left out.
- **Four text sizes** ("every single font size, heading, card, spacing", 30 Dec 2026): 20 for what a page or a question is called, 16.5 for headings, 14.5 for names, values and larger buttons, 13 for the rest.
  It was ten. **Every card begins the same:** the first name's middle 19.5 from the top (`CELL.name`, `ROW / 2 + NAME`), under its pictures as much room as under a line, and what is at the right of a name on the
  middle of its two lines (`row.middle`). Built both: "do all that stuff, build it and copy in".
- **Nothing is said over and over:** with the party badge off its page says so once at the top, with a button to the switch, and the settings keep their own lines. Pictures that are dimmed say why
  in the line over them.
- **The open colours fill the line,** and the module's own isn't among them a second time.
- **A taller tracker in the window** goes up as far as there is room, and then fades at its foot; it was cut off.
Not taken from the review: a quieter card for what is new (its gold was asked for on 28 Dec), and no lines under the group names.
Shown and not picked: A, today's window with duller controls; C, no cards at all; and the game's sliders and check boxes.

## Quests from other zones on Sorting (28 Dec 2026)
Asked for: "where would this go in settings if people wanted to turn this off? ... I think this should be a part of the main tracker settings. But how would we adequately show this to the user". What
it is: `also-here.md`.

- **Tracker settings, Sorting page, under Current zone first:** the same in every module, and the two are about the zone you're in. **On for everybody,** also who had the tracker before (28 Dec 2026: "I would actually like this to be defaulted on for people ... but yeah, still keep the new notification there for them. So ... they can turn it off"); it was built to start off.
- **The window's own tracker shows it:** one of Winterspring's two quests, finished, is under "Also here" in the zone you're in; switched off, it goes back. Winterspring stays either way: Zone spacing shows only between two folded zones.
- **Two ways to it:** a card on General tells of it once, also that it can be turned off, until it is followed or closed (not who has switched it off already); a click on "Also here" in the window's own tracker. In the real tracker the mouse on it says what it is and a click does nothing (30 Dec 2026: "Remove that functionality. You shouldn't add the things like that there without telling me").
- **The card of what is new is lit** (28 Dec 2026: "can we make that box more noticeable? Maybe like a very, very subtle pulse with ... a golden ring around it or something like that ... maybe a different background"). Picked: **C**, a warm
  ground, a thin gold line, a soft light outside it and Show me in gold. Line and light breathe together, three seconds for one breath; without animations they stay lit. For every such card, and gone with it. Shown and not
  picked: A, only the gold line; B, the line and the ground.
- **News one at a time:** the newest that isn't told yet, the next one when the window is opened again. All of it at once only from the messenger's Show me (`messenger.md`). Zone maps' card is otherwise as it was.

## Undo and Redo in the bar at the foot (26 Dec 2026)
Asked for: "Whenever we undo a change, which might be by accident, like, is there a redo? ... we probably should remove the undo and any logic it has there on the top right ... The undo should
probably be within the footer tray that comes out if they make a change there. And that's only for up until they save or use the frame with those changes." Three ways as pictures; picked: **A, two arrows** ("Build A").

- **Two arrows left of Discard, Undo and the same one mirrored for Redo.** The one with nothing to do is dimmed. At the top of the window there is only the cross.
- **With the mouse on one, the bar's line says what it will do:** "Undo puts Quest spacing back to 4", "Redo sets Title style to Band". A click goes to the page of what it changed and lights its line, as before.
- **They step through what isn't saved, and nothing else.** Save, Use and closing the window end both; so do Reset all settings and a command in the chat. A new change ends Redo.
- **As with Discard, it is the open module and Tracker settings.** Another module's steps wait there. Clicking another module is no step.
  A setting that is saved from outside meanwhile, as by dragging the tracker's corner, is left alone.
- **After the last Undo, and after Discard, the bar stays for six seconds** (longer while the mouse is on an arrow, no longer once another module is clicked): "Title style is Line again / Nothing left to save", "Changes discarded / Undo brings them back". Its buttons keep
  their places, dimmed, so that nothing moves under the mouse. A change that is put back by hand leaves nothing to undo, and the bar goes at once.
- **Reset to default is one step. Reset all settings still asks, and says that it can't be undone;** `/cqt reset` opens the window at that question instead of resetting.
- **Save and Use don't ask:** the bar has said what they do, and what was saved can be changed again.
- "This is a preview of" became "Preview of": with the arrows there was no room for the longest one.
This comes before what is said about Undo in the sections below: that it stands at the top right, takes back a save, a module or a command, or reaches back to before the window was opened.
Shown and not picked: B, the words "Undo" and "Redo" on buttons (too wide for the longest line); C, a cross on the name of each change, much like the blue arrow on its line.

## One Zones card on Background, and the order of Look (26 Dec 2026)
Asked for: "should the zone style ... not be with inside background", and whether Look is in the right order. Shown: Zone style above or below Zone maps, or on both pages; three orders. Picked: "one card, and one card is for like
zones ... one section in that would be for style, and the other one for the maps background. And then do B, title bar first."

- **Background has a card Zones with Style and Maps in it.** Zone style is no longer on Zone headings, which is one card now; the maps' sliders are on both, as before. In Original the card has only Maps. Away from the card
  (search, Undo) they are Zone style and Zone heading map: `called` on the page has the short name.
- (The list is in other groups since 30 Dec 2026: A calmer window.) **Look goes Title bar, Background, Border, Colours, Sizes & spacing:** from the top of the tracker, then what is round and behind it, then the two pages that go over all of it. A module still opens on Title bar.
  Original has no Border, so there Colours and Sizes & spacing stand one place higher than in the others (Border was last before, so that nothing moved).
Shown and not picked: Background first (a module would open on it, and in Original it is nearly empty); Colours and Sizes & spacing first.

## The other pages by what they change (26 Dec 2026)
Asked for, after Sizes & spacing: "go through every single other settings page and see if there's any kind of enhancements that we could make that are of a similar ilk". Pictures of today beside the new; picked: "Build them all".

- **Names at the left** on Colours, Zone headings, Quest text and Title bar & search. Zone headings no longer has to be rolled. In such a group a colour has its short name ("Zone names"): the group says that they are colours.
- **General has no headings:** each only said again what was under it.
- **Background's foot has two sliders to a line** (`NewFoot`): four in one line ran into their numbers. It is as tall as it has lines, and the page takes what it leaves.
- **One name for one thing:** Title bar background in every module (it was Title background in Original and Title material in Framed). "Quest numbers" are those beside the zones, "Quest count" the one in the title bar.
  Bar spacing beside Bar thickness; Heading map beside Quest map.
- **Where there is no room for how something was,** the word "was" goes first, then the rest: the arrow's hint says it then. Never half a number.
Left as they were: Border, Quest icons, Party badge, Size & position, Sorting, Quest list.

## Sizes & spacing by what it changes (26 Dec 2026)
Asked for: "group up these sliders into like a hierarchy of what they affect ... a bit easier to know what things they're doing", padding in Original too, and it "being descriptive of what kind of padding
it is". Three ways as pictures; picked: "Build the one with names at the left".

- **What two sliders are about stands at their left, with a line that says what it is,** from the outside in: Zone headings, Quests in a zone, Each quest, Progress bars; then Border, which goes round all of
  it (not in Original). All of it is in view without rolling the page. In `O.PAGES`: `{ side = words, line = words, "id", "id" }`.
- **Padding is called Border padding,** and Border thickness is beside it here as well as on Border.
- **Original has Quest area padding too** (schema 24, `F.PlainSpacing`). 7 and 5 are what Comfortable and Compact had there already; it starts at 8 since schema 25 (`themes.md`), and who still had the 7 moves with it. With the headings' maps on, the padding under a zone's last quest ends where the next heading's map starts, 10 over
  that heading's row (`F.PlainRise`): until 26 Dec 2026 the map lay over it and 1 was left ("so close to the zone header below"). A list is 7 taller for each open zone then; without the maps nothing moves. Who had Quest spacing at something else gets the padding that leaves
  their quests where they were. Its least is 3 there: closer, and an icon is on the heading's line.
- Search gives the size of quests before that of headings, and a border's style before its thickness, whatever page comes first (`leads`).
Shown and not picked: A, a card for each with a heading over it (the page had to be rolled); C, each group stepped in under the one it is in (the sliders no longer lined up).

## Zone maps on Background, and clicks behind names and quests (26 Dec 2026)
Asked for: in the preview, "click on the actual zone background section and then the quest background section", which leads to the background effect or the zone maps; the maps "within like the background section
as well", as "a new card below background picture, which specifies like zone maps and shows a preview of that on the zone header ... and then one with it for the quest section"; and to "highlight somehow more so to
the user that zone maps ... are a thing that they can turn off and on". Five sheets of pictures; picked: "Build all three": card 1, the clicks, and note A.

- **Zone maps are on a card on Background, in every module** (at first their own, now Zones, above): a real picture for each map with its slider and switch under it. The picture always has its map, as strong as it is set, also while that is off. A click
  on it switches the map as the switch does; pointing at one that is off tries it in the preview.
- **So Original has a Background page, with that card alone.** The two stay on Zone headings as well, as they were; they belong to Background (the blue dot is there, and the search finds them there).
- **In the preview a zone's name leads to Zone headings, what is behind it to the maps' card, and what is behind an open zone's quests to the same card at the top of the page with Background effect under it.** An effect has a
  place of its own only while quests aren't grouped by zone: it covered nearly all of the free space behind them. In Original the places of a border and a background, which it hasn't got, are gone: they led to Title bar.
- **Players are told once:** a card at the top of General with Show me and a cross, gone for good after either, also after Reset all settings (`toldMaps`, saved at once). Everybody gets it, new players too, but not
  while the module in use has one of the maps on. Both maps stay off until switched on.
Shown and not picked: one choice of four pictures, the maps inside Background picture, Off and On side by side; words over the preview, "New" in the list of pages.

## One list of pages, on cards (26 Dec 2026)
Asked for: "reevaluate the settings ... compare every setting. And I mean every setting." All 75 were compared in every module. Three ways to order the pages as pictures (cards,
sections, tabs); picked: **B, cards** ("I like B"), and then "Yes, go off and build that".

- **The same pages in the same places in every module,** under two headings (others since 30 Dec 2026: A calmer window): Look (Title bar, Background, Border, Colours, Sizes & spacing) and Quests (Zone headings, Quest text, Quest icons,
  Progress bars, Party badge). Only Original lacks one, Border (and of Background it has only the zone maps, above). Before, a page more or less moved the others as you went from module to module. Background effect is on Background now.
- **Every module opens on Title bar.** (Tracker settings' pages: "Tracker settings comes first", below.)
- **What belongs together stands on one card,** two short settings side by side in it; one that is left over keeps to the left half. What every module shares is the last card, in the blue of Tracker settings.
- **Beside another there is room for a few words only** (`short`): what more there is to know is said over the tracker while the mouse is on it. What a setting waits for stands under its name as always, for a slider
  in the place of its bar.
- **Hover style, Text shadow and Untracked marker are pictures.** Hover style: "I would like to see a visual with like a cursor over, like a quest": each is a quest lit that way with the game's own pointer on it.
- **Search highlight colour is Tracker settings',** one for every module (schema 21; it is that of the module in use for who had several).
- **Quest area padding is one of a Layout preset's sizes,** the same in every module (`themes.md`).
Shown and not picked: A (sections with a line between them) and C (tabs on each page).

## Modules, always in view (25 Dec 2026)
Asked for: "You would choose a module and you would go into that module, and inside that module you would then edit the peculiarities with it ... not shared
across other themes", drawn "as if the current UI didn't exist at all, except for the options' words", with "a relaxed, not too comfortable" spacing. Eight designs,
three judges, three finalists as pictures. Picked: **B, "Modules always in view"** ("Build B"). It takes the place of the window under "Fourteen pages"; its names,
lines, Undo and "Requires ..." stand.

- **The modules stand along the top, each in its own title art and rim** (no rims since 30 Dec 2026: A calmer window). A click puts one on and opens it, on the page that was open; Undo takes that back. Under the
  name: "Default settings", or how many the player changed. (Since 26 Dec a click only shows it, until it is saved.)
- **The open one opens into the panel under it:** one line in the module's colours goes round both (a quiet one since 30 Dec 2026).
- **Everything about how the tracker looks belongs to the module,** text size, spacing, icons, bars and badge too (schema 13). Everyone's sizes were copied into each,
  so nobody's tracker changed. A theme that is first put on is as it comes: it takes nothing over from Original any more.
- **What the tracker does and where it stands is behind Tracker settings,** at the top right: the same in every module. A second click goes back.
- **At the left the tracker at its real size, under it the pages in two columns;** at the right the open page. Pointing at a part of that tracker puts a thin white line round it, for picking; it goes
  with the click, and a setting puts none there (26 Dec 2026: "distracting me trying to choose something ... whenever the preview frame is not 100% reflective of what I'm looking at").
  A click on a part leads to its page. It opens nothing there, no colours either (26 Dec 2026: "just bring me to like that page, or like that section").
- **Pictures are always open, four in a row.** Only colours open under their line, with what each colours shown beside it.
- **Gold is only for what is chosen.** The ground is nearly neutral, so that the module's own colours are the only others.
- **Reset this module:** at once, since Undo brings it back. Reset all settings still asks.

Different from the picture: a changed setting has its small arrow after the name still, neutral now; - and + beside a slider only with the gamepad
interface; the window's tracker shows the party badge and an untracked quest, so that their settings have something to show.
Gone: the Theme page, the list of Changed settings (the count on each tab says it), Done, the backgrounds' halves.
**Reviewed by six the same day** ("make sure everything is smooth and no flickers", fixed "at the source ... instead of patching"). What came of it, to keep:
- The real tracker takes a module's change in one picture, frame and list together; in a fight all of it waits, and all of it follows when the fight ends.
- In the window the old look stays until the new one covers it; names and words are never half seen. Only the pages, a line opening, and lines that change
  places move; a try with the mouse and a click are at once.
- What a player changed in the modules survives going back to 1.1.1 for a while (`modulesSchema`), and a damaged file costs only what is damaged: a value of the wrong kind, in a module or not,
  is as it comes (27 Dec).
**The search is in the module** (the same day; asked: "How do we make it apparent to the user ... what module it is that they're searching the settings in and within?").
Three ways as pictures; picked: **B, the box inside the module's panel** ("Build it"), over the open page, saying "Search Darnassus" or "Search Tracker settings".
- What was found comes in two parts, each saying what it changes: the module's own ("Changes only Darnassus"), then Tracker settings ("The same in every module").
  From Tracker settings only those are searched.
- Where the open module has nothing that fits, the modules that do say "3 found" on their tabs. A click on another module or on Tracker settings searches for the
  same there; on the module that is open already it ends the search.
- **Reset this module** stands beside the module's name, which it is about, and stays there during a search.
- Letters inside a word ("reset" in "preset") count only when no setting has a word that starts with them.
Shown and not picked: A, the module only in the words; C, its name as a tag in a box at the top.

### Everything about a part in its own section (26 Dec 2026)
Asked for: "I want each section to be easy for the user to change ... if they're already in that section, rather than having to go to anything that holds it all",
"we need to focus exactly on what it is that they're changing". Two ways as pictures; picked: **B, Title bar and Zone headings each a section of its own**.

- **The page of a part has all of it:** its colours, spacing and maps too, and last what every module shares about it. **Colours** and **Spacing** stay, as
  overviews. A setting on two pages is one setting: counted, found and undone once, and found under its part (`O.HOME`).
- **What every module shares looks like Tracker settings wherever it stands:** the button at the top, those pages and the block on a part's page have one
  cool, slightly lighter ground, and the block the button's sign and name. Asked for as "a different background colour or something like that"; also drawn: a stronger blue, which
  pulls the eye from the settings, and a warm one, which is hardly told from the module's.
- **Zone style** (26 Dec 2026, `themes.md`) was the first setting of Zone headings, and is in the card Zones on Background now: how the quests are told from the heading, in two pictures, the module's own start first.
- **Opacity is pinned under the pictures of Background,** since it was out of sight below them. With an effect its strength is beside it.
- **Zone heading map and Quest map have a switch before their slider** (schema 14): off is a choice of its own, and the strength is kept for when it goes on
  again. The slider starts at 5% now; one that stood lower became a switch that is off.
- **A page fades at an end that has more past it,** in the ground's own colour, and not where it ends.
- **Title bar background** (Title bar artwork until 26 Dec 2026) **shows the minimized bar alone,** three in a row, with the look's own rim and only the word on it. A choice's picture shows only what is chosen: the buttons have a choice of their own.
Shown and not picked: A, one section "Title & headings".

### Changes are saved first (26 Dec 2026)
Asked for: "how do they save the module? How is it alerted to the user that they need to save the module? ... only whenever it saves then does that get applied to their
external tracker." Three ways as pictures; picked: **A, a bar that comes out at the window's foot** ("Build the bottom bar").

- **A change shows only on the window's own tracker.** With the first one the bar comes out: "3 changes are not on your tracker yet", their names, Discard, and a gold
  Save to tracker. Saved, it says so for a moment and goes. Where the tracker is and how large (Tracker scale, width, height) is tried on the real one, since the window
  can't show it, and goes back if it isn't saved.
- **Blue means "not saved" and nothing else:** on the module's tab, beside the page's name, and on the line an arrow with "was 15.7", which goes back to that. It took the
  place of the grey arrow that reset a setting. Tabs say "Default settings" or "Your settings" otherwise (nothing since 30 Dec 2026).
- **Another module is only shown.** "In use" stays on the tracker's own; the bar's button says "Use Thunder Bluff". Each module keeps its unsaved changes while the window is open,
  and can be saved without being used: the next section.
- **Reset to default** beside the module's name, a change like any other. Reset all settings and the chat commands are saved at once; the first asks.
- **Undo stays at the top right,** with what it takes back in words beside it, and goes to the page of what it took back. It takes a save back too. After the window was
  closed, what was saved together is taken back together.
- **Closing with something unsaved asks:** Keep editing, Discard, Save. A module that was only looked at isn't asked about.
Shown and not picked: B, the button at the top beside Undo; C, the bar inside the module's panel.

### Saving a module that isn't in use (26 Dec 2026)
Asked for: "you'll have unsaved changes that you can only change by clicking Use. Is it possible to have maybe like an extra button that would appear to the left ... save current, like, module settings ...
or all module settings". Four ways and three wordings as pictures; picked: **1, a Save beside Use** ("Build 1").

- **Saving and using are two things.** Only Use changes which module is on the tracker. It saves the open module's changes too, as before.
- **A quiet button left of the gold one saves all there is to save, in every module,** and the tracker keeps its own. It is named by the one thing there is ("Save Thunder Bluff", "Save Tracker settings"),
  or "Save all changes". It is there only with something to save that the gold button wouldn't, or wouldn't without switching.
- **Discard and the gold button are about the open module** and Tracker settings. Discard isn't there with nothing changed in those. Never more than three buttons.
- **The line says what a save does to the tracker:** "Your tracker still uses Darnassus. Saving won't change it", or "Saving updates it too" when its own module or Tracker settings are among the changes.
- **In the module in use the bar stays out while another one isn't saved.** With nothing changed in it, the only button is a gold "Save Thunder Bluff".
- **After a save it says for four seconds what is saved, and what is left.** What is left is offered in the same place as the button that was clicked, so only after that; and the second click of a double click
  does nothing.
- **Closing the window and saving no longer puts the open module on the tracker.** Undo takes one save back, whole.
Shown and not picked: 2, Save at the foot and Use on the tab; 3, a small Save on each tab; 4, one Save and a switch for Use. Wordings: "Save changes"; "Save without using" with "Save and use".

A sixth module needs a second row of tabs, with the panel starting under it (`PLACE` in `UI/OptionsShelf.lua`).
Shown and not picked: A, the window becomes the module's place; C, a stage as when making a character. Turned down before that: a gallery, the tracker as the menu,
a wall of parts, one long column, a photo editor's tray.

## Fourteen pages, by what you look at (25 Dec 2026)
Asked for: "I just want to make it 100 times better and more easy to use", for "a 10-year-old who's just started playing the game to someone
who's a veteran", with texts that "must not be ambiguous"; and, of a first picture, "things should not be compact ... Things should be nicely
and evenly spaced out ... scalable to more themes". Six reviewers (a child, a grown-up who never opens settings, a veteran, a designer, a words
editor and a sceptic) sorted all settings into groups of their own, then judged three rounds of pictures. The user saw the last one and
said "Build it". It takes the place of the pages under "The Look page", "The Theme page", "Six pages" and "Seven pages" below;
"How it feels" stands, with the changes at its end.

- **A list at the left under three headings:** Appearance (Theme, Background, Border, Colours), Elements (Title bar, Zone headings, Quest text,
  Quest icons, Progress bars, Party badge) and Tracker (Size & position, Spacing, Quest list, General). The search box is over it.
- **The tracker alone in the middle,** at its real size, always in the same place. **A click on any part of it opens that part's settings.** One line
  under it says what the mouse is on, or more about a setting that needs more than the line under its name.
- **One setting a line at the right,** with the same height and room for each. Pictures and colours show under their line when it is opened, one at a time.
  Few pages roll, and only while something is open.
- **What a change touches is said once, at the top of its block:** "Per-theme settings: Darnassus" or "Shared by all themes".
- **At the foot: Undo, with the last change in words,** Changed settings, and Done. Changed settings lists what differs from how it came, each with a blue
  arrow that resets only that; the same arrow stands beside a changed setting's name on its page. Undo goes on after the window was closed ("Undo older").
- **A setting that waits for another is dimmed, and the line under its name says "Requires ...".** Open, it stays open while its switch goes off, so nothing jumps.
- **A setting's name is the usual term for it, and one line always under the name says what it does:** "Opacity", "0% is fully transparent, 100% is
  solid". One to four words, never a sentence; the line fits its width in the game's font and has no full stop at its end. See "Terms, with
  a line under each" below for the first try, which had no terms.
- **Everyone's settings look as they did.** The border's thickness and a picture's speed were words and are numbers now; the old words are read (schema 11).

What it changes of earlier picks:
- 24 Dec, the Theme page's words under the tracker, then tabs, with the backgrounds in named sets: now pages in the list. The plain tracker's 17 backgrounds are
  in two halves with a button between them.
- 24 Dec, the tracker over its choices: now beside them.
- 22 Dec, seven pages by what you want to do, each setting in one place: a colour is on Colours and on its part, and Text size on Quest text and on Size
  & position. The links between sections went, as nothing is apart any more.
- **Text size moves quests and zone headings together;** Zone headings still has a size of its own, which starts one over the text's.
- A theme with no picture has nothing filled behind it: its border was. Opacity rests at 0% there, and dragging it puts Plain dark behind the quests.

Taken away: Show sections, the Themes switch ("No theme" is a picture, called Original since), the Custom card, the links, the long boxes of text, and two ways to mark
searched letters (whoever has one keeps it).

Found while building it, and different from the pictures:
- The window's own tracker shows a dungeon quest, [58D], and a group's, [60+], so that Quest level has something to show.
- Changed settings is in the order of the pages, and shows a colour as its square. Undo calls one from the squares "custom colour".
- Four texts promised something else than the tracker does, and were changed: the heading colour without a theme is of all zone names alike;
  Text shadow helps on a bright background; Line spacing is also the gap under a quest's title; Zone spacing with a theme is also the gap
  below a heading.

After the first look at it in the game (25 Dec 2026):
- "I noticed you have removed the party styles for the words type": the window had squeezed the badge's six word styles into one, "In words".
  They are back, as a setting of their own, **Badge label: Icon / Text**, over Badge style, whose six pictures follow it. The
  words were asked to be "redesigned a wee bit": the word stands where the person does, in its colour, before the number, without
  brackets; Split gives it a block of its own; dark letters on a light box have no shadow any more, the number beside the person too.
- "It's flickering": a change emptied the real tracker's list and drew it a picture later. **A click, a switch and Undo now change it in one
  go;** what is dragged is followed as often as the list can be drawn with rests between. Settings that touch no quest leave the quests alone.

### Terms, with a line under each (25 Dec 2026)
"It's almost like you're explaining to a 5-year-old. Can you bring back terminology? You know, with like subtitles ... to then expand upon its
point, rather than making the title ... childish ... it's actually now hard to understand what it actually is, because the terminology is
basically gone." The first try had been worded for a 10-year-old and tested on a reader who saw nothing else: names were plain sentences ("How
dark", "Between quests", "Show them too"), and what a setting does stood only under the tracker, while the mouse was on it.

- **Names are terms again** (Opacity, Quest spacing, Show untracked quests), as other add-ons and the game's own settings have them.
- **What it does is always in view, under the name.** Lines are 60 high for it, and the control stands level with the name.
- **Choices have the names they had before the window:** Glyph only, Dark chip, Dimmed title, Undiscovered, Comfortable and Compact.
- **The search still finds the plain words** ("bigger letters", "how dark").

Shown and not picked: everything about a part in one column with the themes under the tracker ("it looks really cluttered"); small pictures on closed
lines; arrows that go round at their ends; a finished quest that leads to its place in the list instead of its colour.

## The Look page: themes on a switch, and Title & maps (24 Dec 2026)
Asked for: to "customize basically anything around these new themes", their header and the strength of the maps too, and a preview that
is what the tracker really looks like. Picked from pictures. It is the page below with these changes:

- **The page is called Look,** with the name of the look that is on under it, since the plain tracker is no theme.
- **Themes, the first tab, has a switch.** Off is the plain tracker; on brings back the theme that was on last. Beside it are the two
  themes, and what you changed.
- **Title & maps is a tab of its own:** the title's picture, and a slider each for the zone's map on headings and behind quests. Only a theme
  has these, so the tab is there while one is on. Found by the search without one, they lead to the switch.
- **Title is one more part in Colours.**
- **The page's tracker has the real one's heights, line by line,** in every look.

Shown and not picked: the title and the maps on the Background tab; Off, Faint and Clear for the maps.

### Effects, a tab of its own (24 Dec 2026)
Picked from a picture, with the effects themselves (`themes.md`).

- **After Background, and only with a theme on,** like Title & maps: the plain tracker has no effects. (Since 26 Dec 2026 Framed has all of them and Original those on a quest: `themes.md`.)
- **Two lists down its side,** Background and Quest focus, as the plain tracker's backgrounds are in sets; every effect of the theme is in view.
- **The tracker above shows it moving:** pointing at one tries it. In Quest focus its quests can be clicked, to see it play there, and
  one is played as you point at it.
- **Few settings:** Strength, and Place (Behind the words or In front) for those that can go in front. What plays on a quest has none.

## The Theme page: one line of choices under a real tracker (24 Dec 2026)
Asked for: "it looks like you're trying to cram a lot of stuff into a small space ... I don't want you to be limited by the size ...
a complete redesign of the style ... the best UI with the best kind of interactions, placement, elements, display ... keeping
like the settings that we kind of have today", for the Theme page only. Picked from pictures over three rounds: **A, "One line
of choices", with A1 for many backgrounds.** It takes the place of the page under "Six pages" below; every setting is still there.

- **The window is 980 x 720,** was 790 x 640, on every page, so it never jumps. The other pages have wider rows. It opens beside
  the tracker where the screen has room for both, so the real one stays in view.
- **A tracker at its real size hangs over a picture of the game world,** the forest path behind the films on the add-on's page
  (`tools/scene.py`). It was an opening in the window at first, with the player's own game showing through; seen in the game, that was
  "a bit strange ... so transparent it looks broken". None shows a piece of the same picture. The small pictures of
  themes, borders and words keep a plain ground, as leaves vied with what they show.
- **Six words under it,** Theme, Background, Border, Colours, Icons and Text, and every one works the same way in the same
  place: what to choose from on one line, the fine tuning on one line below it, and only what the choice has.
- **Clicking a part of the tracker opens its colours.** In Colours the nine parts stand by name beside the tracker, each level with
  a place it shows.
- **Theme says what you changed,** each with a cross that puts just that back. "Put it all back", and on the other
  words "Put the border back" and so on, stands in the bottom right corner of the picture, only while there is something to put back.
  It was at the right of the words until a theme's one word more left no room (seen in game 24 Dec 2026). Their question then, "is there a better
  place for that text to go?": the corner was picked over inside the section, where Border, Colours and the plain tracker's
  Background are full, and over under the look's name, where it ran into the names in Colours. No counts any more.
- **Backgrounds are in sets by the theme they were made for** ("there might be, I don't know, Thunderbluff backgrounds"): the names
  down the side, all of one set beside them, None in each. It opens at the set of the one in use, and a dot says where that is
  while you look in another. Six names show, then the list scrolls. Any background still went
  with any theme then; now a theme shows only its own and Plain dark, and the plain tracker's are in two sets (`themes.md`).
- **Undo is always there,** dimmed while there is nothing to take back, so nothing beside it moves.

Shown and not picked: B, one part at a time with a way back; C, a page without the side column and all of it in view; D, the themes
first, then five steps. For many backgrounds,
A2 (one long line with a map under it) and A3 (sets first, then their pictures). The page's list of parts, its cards with counts,
the lines round the picked part on the tracker and the teal light in the window's lower corners went.

## How it feels (24 Dec 2026)
Asked for: "a very nice and smooth experience for the tracker settings as well", carried over from Clean Quest Log, where the user
had just picked how settings should feel ("It must feel very tactile", no flickering, "smooth"). Playground:
https://claude.ai/artifact/KFhLzT2AuqjqJD6cxdruE3. The look is unchanged and no setting was added. The numbers picked there
(movement Crisp, the waits, how a slider catches) are at the top of what uses them in `UI/OptionsMotion.lua` and `UI/Options.lua`.

- **It answers as the mouse goes down,** not as it is let go. Sliding off before letting go takes the change back; held down, the
  mouse can go along a row of choices. Done, Reset to defaults and what puts things back still act when let go.
- **What marks a choice glides** to the next one, from wherever it is, and can change its mind on the way. Nobody waits for it.
- **Sliders go with the hand** and settle on a step. A small mark shows the usual value, where they catch lightly; a double click goes
  back to it. The arrow keys turn what the mouse is on, but not in combat (the game bars add-ons from passing keys on there).
- **Nothing flashes on the way past.** The tracker on the Theme page tries a choice once the mouse has rested on it for a tenth of a second, and goes
  from one to the next without the saved look in between. Its backgrounds dissolve. So crossing the pictures is less work than before.
- **Pages and tabs change softly:** the old words are gone before the new ones come. A link or a search result opens its page
  at the setting, instead of at the top and then scrolling to it.
- **One Undo for the last change,** beside Done, on every page, until the window closes; it took the place of one on the Theme
  page. A drag, or a run of steps with the arrow keys, is one change; what else happened between two steps (the
  tracker moved, a zone pinned) stays. `/cqt compact`, `comfortable` and `reset` count too while the window is open.

Different from the Log: **the wheel never turns a slider,** since these pages scroll and its don't: over one it scrolls the page, as
everywhere else. Until 26 Dec 2026 it turned one right under the mouse, and the user kept changing settings by accident while scrolling. **The real tracker changes at once,** without
blending: it is drawn from Blizzard's own parts, and drawing all of it each frame costs too much. Animation speed None (and combat)
makes every movement instant, but for the background and focus effects (30 Dec 2026, below).

Changed with the fourteen pages (25 Dec 2026): **after a line opens or closes, or a page turns, nothing counts as clicked until the mouse has moved 6 units,**
as something else may stand under it by then; only a second click on the same line closes it at once. The window's own tracker is always in view, and every
setting is tried on it, not only looks. Undo reaches back to before the window was opened. **While the real tracker is moved the window steps aside.** With a
controller the line under the tracker follows it, and a press does all that a click does. Since 26 Dec 2026 the D-pad goes everywhere in the window, by where things are
(`UI/OptionsGamepad.lua`): what takes a press is found by itself, so new settings need nothing for it.

## Six pages, and a Theme page with tabs (24 Dec 2026)
Asked for: things to take away and tidy round the themes, "potentially even adding in like horizontal tabs". What the themes
do is in `themes.md`. Picked from pictures: **all six removals, and tabs on the Theme page only.** The page itself was redesigned the
same day (above).

- **Theme & background and Colours became one page, Theme.** It fits the window without scrolling, where the two were nearly
  six windows long: the themes on top, a small tracker on the left, and Colours, Background and Border as tabs beside it. The
  quest icon styles and Bold moved in. The other pages keep their rows and sections.
- **Point to try, click to keep.** Pointing changes the small tracker only.
- **Any colour** opens the game's colour wheel. An add-on can't open it while the gamepad interface is on, so there the page
  has only its squares.
- **Taken away:** the "Your own look is kept" notice; the Background switch and the warm and night groups; four of the border's
  six rows; the Rounded corners switch; the second untracked colour; the second Colour titles by difficulty. With them went Set by
  the theme (nothing is greyed out for a theme now) and Reset colours (Reset this theme).
- **A part whose feature is off** can still be coloured, and has a link to its switch.
- **The page does nothing while it isn't on screen,** and a tab's pictures are made when the tab is first opened.

## Seven pages and a search box (22 Dec 2026)
Report and playground: https://claude.ai/artifact/79BKTWEn5VAeZUxurhHy2J. Asked for: a review of where each setting sits,
and a search with a drop-down that shows the path to a setting. Picked: **the recommended layout, all of it.**

- **Grouped by what you want to do,** not by when a setting was added: General, Theme & background, Quest list, Quest
  style, Size & spacing, Colours, Party. Each setting is in one place (only colouring titles by
  difficulty is on two). (Background and Border were each on two pages, and
  Search, Animations and Extras were pages of one to three settings.)
- **Where the parts of one thing are apart, links join them:** "Size", "Spacing" and "Colour" at the right of a section lead
  to that thing's settings on other pages.
- **A greyed-out setting names what it needs** ("Needs "Show progress bars""), and the name is a link to it. A setting the
  theme decides says "Set by the theme". Before, this was only in a tooltip.
- **Names read on their own** (Border finish, not Finish), because the search shows them away from their page.
- **Search box in the side column, under the name.** Pages and single cards are found too, by other words for them as well,
  and with a slip in the typing. Choosing a result opens its page and lights the setting for a moment. Up, Down, Enter
  and Esc work.
- **The list is short lines under page names.** The first one gave each result two lines (its name, then its whole path)
  and its value; tried in the game the same day it was "quite wordy". Now a page's name stands once over its results, each
  one line with its section in small grey at the right, and no values or count. A section's own name and a setting's
  cards are left out unless they are what was typed. The wheel glides, and the rows fade out where the list goes on.
- **Each page is built when it is first opened,** so the window comes up at once. All seven together took about ten times
  the work and held the game up the first time. Nothing on screen differs.
- **Saved settings are untouched:** only where they show has moved. **Reset colours** now puts the search highlight back
  too, since its colour is on that page.

Shown and not picked: today's pages with only the search added; pages by part (all of Zones together, all of Icons
together); the box in the top bar.

## Where a new player's tracker starts (26 Dec 2026)
Asked for: "the tracker first appears at the same coordinates as blizzards for people's on the first download ... with its same dimensions". It started at a
fixed spot, on top of a larger minimap. Now its place, width and maximum height are read from Blizzard's own tracker (`UI/FramePlace.lua`), wherever the
player has it in Edit Mode. The width counts the room its icons hang in, as the box round it in Edit Mode does (290, not 260).
**The maximum height is 0.7 of Blizzard's** (the same day): "maybe about 30% smaller ... it seems kind of big, to be honest, compared to Blizzard's tracker". Blizzard's is the room set aside
for its tracker, 800 as a rule, which it seldom fills; ours fills it with a long list. So 560 as a rule.
**Reset all settings goes back to the same place.** Whoever has the add-on already keeps theirs; only the arrow beside Width and Maximum height now leads to Blizzard's.

## Tracker settings comes first (26 Dec 2026)
Asked for: "is there a better way that we can ... denote that tracker settings is the top level citizen, and make it really obvious"; "sorting should be a top level
configuration only for all of the modules"; modules "are really kind of primarily for configuring that current module". Two ways as pictures; picked: **A, the first tile in the row**,
over B, a bar over the modules. This takes the place of the button at the top right, and of the blue cards with shared settings on the modules' pages.

- **Tracker settings is the first tab,** blue, set apart from the modules by a line, and opens into the panel as they do. A second click no longer goes back: a tab stays open.
- **A setting is on one side only.** A module's pages have what the module keeps for itself; what is the same in every module is in Tracker settings and nowhere else. The search in a
  module still finds both.
- **Six pages, one subject each:** General (on and off, Language, Animation, Defaults), Size & position, Title bar & search; Sorting, Quest list, Party badge. Language is near the top of General:
  "one of the first things at the top there". Animation is one setting, so a card and no page.
- **Quest level is Tracker settings',** what the list says and not how it looks; **Untracked marker is each module's** (schema 22). Quest level is that of the module in use; each module has the marker there was.

## Animation speed holds back no effect (30 Dec 2026)
Background effect and Focus effect no longer require animations, and can be chosen and seen with Animation speed Off ("That should not be the case"). Under Animation speed it says that they
play at any speed. The window's own tracker shows them in the same way; the hover and the window's own pages and buttons still go by Animation speed. Why: `themes.md`, The themes' effects.

## Opens on Tracker settings, and sorted from the start (26 Dec 2026)
**The window opens on Tracker settings, General, every time** ("I want it that whenever you open up first time, or any time you open up the settings, it always
opens up with the tracker settings on"). A click on a module still goes to the page of it that was open last.
**A new player's quests are sorted Easiest first, and completed quests go to the bottom.** Whoever has the add-on already keeps their order.

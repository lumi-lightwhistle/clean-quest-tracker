# Decisions: themes, backgrounds and hover

## Zone style: Flat and Sunken, and one spacing in every module (26 Dec 2026)
Asked for: "hard to discern what's the header and what's the content", and then "something like a sunken quest list ... but specifically for quests", "very similar to what we do in the clean
quest log". Eight rounds of pictures.

- **Sunken:** each open zone's quests lie lower than the headings: a dark floor, a shadow from the heading over them and from the sides, and at the foot the lit edge of
  the next heading. The headings are a little lighter, and an open one has no line. The zone's map stays on top of the floor, as clear as it is set.
- **Flat:** a line under the heading and nothing else. In Framed it is Original's own gold line, from edge to edge; in the themes the faint one they had. The line over a heading, where a zone's
  quests end (25 Dec 2026, below), is gone in all of them: "should our flat actually not include the divider above?"
- **A setting, Zone style, at the top of Zone headings** in every module but Original. Adventurer, Thunder Bluff and Darnassus start with Sunken. **Framed starts with Flat:** whoever had a
  background before keeps what they had, "and allow them to switch to anything new that's added".
- **Sunken needs a background and Group quests by zone.** Without them it is Flat.
- **The same settings give the same spacing in every module:** "there is little difference whenever the user goes between each of the themes from what they already have". At the usual Zone spacing it is
  nearly 1.1.1's: a list of 479 units there is 490 in Framed; it was about 580. The themes have Framed's, to the unit, with the same Zone style and whatever the icons are (`icons.md`). The rest of the difference is the room for a heading whose edge can be seen (Sunken, a zone map, a theme).
- **The Zone spacing slider goes from snug to roomy.** Under its usual 10 it takes room off the headings; over it, it opens up all round them.
- **Quest area padding** (the same day, asked for as "the overall padding for that container for top and bottom only"): the room above a zone's first quest and below its last, 0 to 20, on Spacing
  and Zone headings, since schema 24 in Original too (`settings.md`). The last zone has it down to the border.
- **It is one of a Layout preset's sizes: 8 in Comfortable, which every module starts with (7 until schema 25, the user's wish on 26 Dec 2026), 5 in Compact** (schema 21, 26 Dec 2026). Before, it was no part of a preset and went with Zone style, 10 with Sunken and 7 with Flat, so
  Comfortable in Darnassus and in Thunder Bluff could be two different spacings: "some of them seem to be using different settings overall". The 3 more that sunken quests need for the shadow over them
  are added as the list is drawn (`SHADE`, `UI/FrameTheme.lua`), and no part of the number: 7 is 7 in every module. A padding from before is as much as it was.
- Shown and not picked: raised headings, a deep hollow with round corners round each zone's quests, other mixes of the two, and a third style named Simple (Flat took its line).

## Charcoal, and only plain backgrounds (26 and 27 Dec 2026)
Asked for: "different tones then of dark kind of leading into gray". Six were built beside Plain dark; once they were in the game: "remove dark gray, gray, slate, and dark brown, and graphite. Charcoal is the only one really that kind of helps."

- **Charcoal,** one flat colour, in every module that has a background. Plain dark is as it was and still the start; they share its Opacity, and a zone's map shows on both.
- **Nothing among the backgrounds moves** (27 Dec 2026): "remove all of the fucking animated embers, golden light, autumn leaves, etc. But don't remove the background effects." The last nine went: Embers,
  Golden light, Autumn leaves, Star dust, Elune's moon, Turning sky, Moonlit clouds, Moonwell and Soft snow, with their pictures, their Picture intensity and Picture speed, and the code that moved them.
  Who had one has Plain dark, as dark as they had made it (schema 28). Something that moves is a Background effect.
- **A theme has its own background and the plain ones.**
- **The strip behind the search box is darker than Charcoal,** not lighter as on the others.
- **Tried and dropped:** Graphite, Dark grey, Grey, Slate, Dark brown; and gradients, from charcoal and from Plain dark (into lighter grey, blue, copper, green), as pictures only: "they're not getting the new colors".

## Sizes: icons and titles as in Original (26 Dec 2026)
Asked for: "for all of our themes, can you bring the size of the icons ... so as they match the size of Blizzard's default? ... in our themes, it looks like
the text size is actually bigger than what it is in original and framed."

- **A setting means the same in every module.** Text size 13 writes a quest's name at 13. A theme's were written at 14 since 24 Dec, to stand
  out, and no setting said so. Icon size 24 gives icons that look as big as Blizzard's in every style; a theme's were a third larger (`icons.md`).
- **Picked: 3 + 4** (Blizzard's size with a larger "?", and titles as in Original). Not picked: icons halfway, and all of the icon shrunk alike, where the "?" is as small as it was when it
  was called "really small and hard to see".
- The deeper Text shadow the themes start with stays: it is a setting.
- **The themes' own icons went altogether later the same day** (`icons.md`).
- Lists got shorter by it: about 4 in 100 for a usual one, 12 for ten quests of one line. The 6 units more between two quests stayed, until later the same day (above).

## Adventurer and Thunder Bluff (24 Dec 2026)
Asked for: themes with an idea of their own instead of recolours of one design, made from the game's art, where "content is king".
Locked from pictures after thirteen rounds, and the maps' strengths and their settings after a fourteenth. Built in steps, and all
of it is in.

- **Your plain tracker is no theme.** It stays exactly as it is (but in a border or on a background: the section after Darnassus), and themes are off until a player turns one on. What was called
  Original was called "Your plain tracker" then (Original again since 25 Dec, below); its saved name is still `original`.
- **The same layout, darkness and bands in all of them.** Only the title's picture, the border, the colours and the icons differ. Quest titles
  are coloured by difficulty. (They were also a size larger than the setting said until 26 Dec 2026: Sizes, above.)
- **Adventurer:** the old world map in the title, gold words, bronze border, near-black brown ground, Clean icons (`icons.md`).
- **Thunder Bluff:** Mulgore in blue and green in the title, pale words, a blue-green border, near-black ground, Clean icons, sage when focused.
- **The title pictures are the game's own files,** cropped and tinted while playing: the Eastern Kingdoms loading screen, and the scene
  behind the Tauren as a character is made. On a wide tracker the map stops short of the characters who stand on that loading screen.
- **Nothing in a theme's light moves.** Lamplight, embers, passing sun and seeds were tried and dropped. What moves is its effects (below).
- **Backgrounds in a theme:** None, its own (a still, soft light under the title) and Plain dark (since 26 Dec 2026 Charcoal too, above), with only Darkness beside them. The
  moving ones stay with the plain tracker, in two sets, Warm and Night sky.
- **Borders:** Bronze, Silver, Aged and Dark bronze everywhere, Blue-green with Thunder Bluff only and Violet with Darnassus only. Silver became a line like the
  others, so every border has Fine, Standard and Heavy, and corners.
- **Moonglow is gone.** Whoever had it on is back on their plain tracker as they left it, and one line in the chat says so, once. Its
  star dust stays as a background, its moon icons went with it.
- **Each zone's own map** is on its heading, from faint under the name to strong at the right, and goes on behind an open zone's quests.
  It is the game's map with what you have explored on it, cut where a well-known place of the zone stands between its name and its count.
  Dungeons and raids have their painting from the Adventure Guide there. Every zone is made as light as the next.
- **How strong the maps are is the player's:** "The user should have full control over everything. Instead of off, faint, and clear, offer
  the user a slider." On headings it is 60% once switched on, which is the look that was picked, and goes on from there to the map in all its
  colours, on closed zones too. Behind quests it is 25%. The shade under a heading's count stays at any strength. A closed zone's map is
  fainter, and comes up while the mouse is on its heading.
- **Every theme starts with both maps off** (26 Dec 2026: "The defaults for each of the themes here will be with the zone heading map off and the
  quest map off. Whenever they are on though, for any theme, the default settings for them will be 60% for the zone heading map and 25% for the
  quest map"). They were on, with 30% behind the quests. Whoever had set a map's strength keeps that map on (schema 16).
- **The title's picture and colour are the player's too:** the theme's own picture, or none. Since 26 Dec 2026 a theme no longer offers the others' pictures: "Those should still be only for
  each module."
- **Three more backgrounds for the title bar, in every theme's own colours** (26 Dec 2026), for players who want "more of a vibe" than "a real image". A theme still starts with its picture.
  **Frosted glass:** that picture melted into soft colours, with a thin light round its edge. **Silk:** slow folds of the theme's two colours. **Two colours:** one from each side,
  dark between. Original and Framed don't have them; their titles have rounds of their own. Not picked: clear glass, glass capsules, soft light from above, sheen, a plain tint.
  The game can't blur what is behind the tracker, so the frost is made beforehand from the theme's picture.
- **A closed zone's heading is as tall as an open one's.** It was a little lower at first: "I don't think that's intended."
- **The theme's line lay where a zone's quests end** (25 Dec 2026, until 26 Dec: Zone style, above), from edge to edge on top of the heading that follows, with two units
  more room over it. Every heading, open or closed, has only a faint line at its foot. Both lie over a dark
  hairline one screen pixel high. Before, the line lay under an open heading, between a zone and its own quests, and nothing marked where they stop: "there's no real easy
  discernment". Five reviewers who couldn't see each other's answers compared ten ways in every case in all three themes, and all chose
  this one; the user then asked for it to be built. Dropped: a line both over and under a heading (a box), lighter headings (they look
  like the light on a focused quest), darker quests, a shadow, and room alone. An open zone that follows a closed one starts with the
  faint line: else a closed zone between two open ones has the theme's line on both sides and looks picked.

## Darnassus (25 Dec 2026)
The third theme, on the same layout. Locked from pictures, part by part.

- **Violet with a moonwell tint.** Silver was "too much kind of going on"; the tint is there "like how it was done with Thunder Bluff and
  its green tint". Violet fading into turquoise makes blue on the way, so the two meet only at the border's corners and the bars' ends.
- **Moonlit temple in the title:** the game's own scene behind the night elves as a character is made, tinted while playing.
- **Behind the quests:** Temple pond ("dead on"; what it starts with since 26 Dec 2026, the user's pick), Wisp ("I really love the Wisp"; the start before), Butterflies, Violet boughs, Nightsaber.
  **On a quest you focus:** Wisp (what it starts with; the White stag at first), Falling star, Moon lily, White stag, Portal, and Map ping and Level up in its colours.
- **The Wisp knows where the words are.** It wanders in loose curves over the right half, clear of them, and once a visit it sprints in and
  comes back in no hurry. It is small only in the sprint. Earlier ones explored too much, or played it too safe.
- **Animals' steps fit the ground:** the nightsaber and the stag go as far as the game's own do with each turn of their legs.
- **Dropped:** an owl, a spider, a waterfall, a moonwell, a moon, an ancient, a vine, a glaive, an arrow, claws, leaves and others: "plonked
  down in the bottom right corner", or too purple.

## The plain tracker in a border or on a background (25 Dec 2026)
Asked for with a screenshot of the plain tracker with both on: "if we go on to Adventurer, you can see that Winterspring is flush with the
bottom. It's all one coherent piece whenever it's got its border and background."

- **It is one piece with them.** Lines run from edge to edge (since 26 Dec 2026 only the one under a heading: Zone style, at the top), a folded zone at the end of the list sits flush on the bottom, a zone's
  heading has the room of a theme's, and the shade behind "Quests" is gone. It is drawn by the code that draws a theme's bands
  (`UI/FrameTheme.lua`, `FRAMED`), so the two can't drift apart.
- **By itself, no setting:** with a border, a background or both. With neither the tracker is exactly as it was, and a background at 0%
  is none.
- **Only the lines and the room.** Colours, icons, text and its size stay the plain tracker's. No picture, no light on a focused quest, and no maps or
  effects until they are switched on. Nothing is darkened between the lines either: under a faint background that made stripes.
- **A folded zone at the end has no line under it,** in the themes neither (seen in the game: "Winterspring still has its own divider line below it"): the
  border closes it, and the two together looked double. It has its line where there is empty room under the list.
- The lines take a zone colour the player picked. An open list is a little taller than before: about one row on the list it was picked with.
- **Turned down before it:** eighteen invented headers, dividers and scroll bars for the plain tracker ("trash"), then the themes' parts on
  the bare tracker. Wanted next, on top of this one: the zones' maps on the headings and behind the quests, each with its own strength, and an effect.

### The zones' maps in Original and Framed (26 Dec 2026)
Picked from nine pictures ("go for one and 6"), and to be tried in the game from there. Both maps are off until switched on, as in the themes.

- **Original, "On the line":** headings have only their line there, so the map stands on it, thinner towards the name, and behind the quests it hangs
  from it and is gone at their foot. No edge but the line. A little darkness under it keeps the text clear on snow and sand (`UI/FrameLineMap.lua`).
- **How strong:** 80% on headings and 65% behind quests at first, "and then let me test that in game"; 60% and 25% since the evening of the same day, as in the other modules.
- **Framed, "As in the themes":** the same map in the same place as there, 60% and 25%.
- **Both on the Zone headings page in every module.** The themes and Framed have them on Background too, which Original has no page for ("consistency",
  26 Dec 2026: it is the only thing that Framed had and didn't show there).
- **Not picked:** heading and quests as one piece of map, soft on all four sides, only the zone you are in, only under the mouse, from edge to edge.

### Framed's own titles (26 Dec 2026)
Asked for as "real fresh ... creative changes", not Original's titles over again: ways that only work because there is a frame. Beside the line it has always had, which
stays what everyone starts with, Framed has two (`UI/FramedTitle.lua`, Title style and Title material on the Title bar page):

- **Point:** the line under the title is the border's own metal, joined to it at both sides, with one small point down in the middle. The point
  hangs over the quests that scroll under it.
- **Slim:** that line without the point, and a bar 21.6 units high at any padding. The quests stay where they are: the frame starts lower, also when minimised.
- **Each in one of three materials** ("Yes, all of them"): the stone of the game's Collections window, the slate of its group finder, or your
  faction's deep colour, dark blue or dark red. The stone is laid a pixel to a unit, never stretched.
- **The line's metal follows the border's finish.** Without a border it has the same finish, and with neither border nor background the title is the usual one.
- **The search box keeps the material:** only the box itself is dark, and its blue line rests on the title's own.
- **Sunken list, built and taken out the same day** ("I'm going off on a tangent here. Remove sunken"): the title's stone round the quests as a rim, the list lower in it.
  It changed the whole tracker, not the title, so it didn't belong among these; a Tracker style of its own was drawn in four places, and none was built.
- **Their pictures show only the title,** as the other modules' do: open, with its line, for minimised Line and Point have neither line nor point.
- **Turned down:** the title itself sunk in, drawn twice, light round the word, and a border that fades below the title. The first fifteen were too close to
  Original's. The rest of the 32 weren't picked.

## Five looks to choose from (25 Dec 2026)
"Original, or default ... then one which would be background with border ... then Adventurer, Thunder Bluff, Darnassus ... I can tweak each one, and each one becomes its own
module of sorts ... modules that we work with and can design for."

- **Original, Framed, Adventurer, Thunder Bluff, Darnassus,** in that order along the top of the settings window. "No theme" is called Original.
- **Framed** is the plain tracker in a bronze border on a dark background (93%). It keeps its own settings like a theme, and what isn't changed in it is as
  the add-on comes, not as it is on Original.
- **Each is a module with settings of its own,** all of how the tracker looks, sizes and spacing too (schema 13; `settings.md`, "Modules, always in view").
- **It is still the plain tracker that is drawn** (`Q.Look()` is nil): its icons, colours and backgrounds are Original's to choose from, and nothing is drawn twice.
- **Nobody's tracker changes.** Whoever had a border or a background on Original is on Framed after the update, with all of their settings, and Original is without
  either. (Since 26 Dec Original has no settings for them at all: `title.md`.) Since 27 Dec the room round a zone's quests stays too where Quest spacing was set by hand,
  and a border or background turned on in a visit back to 1.1.1 moves to Framed as well.

## The themes' effects (24 Dec 2026)
Asked for: "a plethora" of moving effects for the background of each theme, from the game's lore and unlike each other, behind the words or
in front of them; and a choice of what plays on a quest as it is focused, each with an off. Picked from films of 27 of them, then built.

- **Behind the quests, one at a time.** Adventurer: Compass (what it starts with since 26 Dec 2026, the user's pick; Undiscovered before), Undiscovered, Gryphon, Spyglass. Thunder Bluff:
  Distant thunder (what it starts with since 26 Dec 2026, the user's pick; Eagle kite before), Eagle kite, Windmill, Kodo caravan, Prairie grass, Peace pipe.
- **On a quest you focus.** Adventurer: Coin flip (what it starts with), Red ink, Written in, Pin drop, Wax seal. Thunder Bluff: Lightning
  (what it starts with), Spirit wolf ("I love the spirit wolf"), Feather, An'she's rays. Every theme: Map ping, Level up. Thunder Bluff had
  the Wax seal too until 25 Dec ("that fits the Adventurer one more"), and a Drum beat, taken out the same day.
- **What each theme starts with was the user's pick on 25 Dec 2026,** once all of it had been in the game; it was Coastline (taken out since), Windmill with Spirit
  wolf, and White stag with Moon and wisp before.
- **Dropped for good:** Sand painting, Sacred wells, Night sky, Ley lines ("a little bit too busy"), Rain on the road ("no one wants
  rain"), and Unfolded map on a focused quest.
- **Compass is quieter than it was shown:** "a little bit too in your face". It was one big dial at the lower right; now a quarter of a
  larger one is let into the bottom corner, in fine lines at under a third of full strength.
- **Each theme keeps its own.** Since 26 Dec 2026 Framed has all of them and Original those on a quest (below).
- **Behind the words is the start.** Only Prairie grass and Peace pipe can go in front of them. There they are plainly in front, as strong as
  behind, with the grass a little lower and thinner so that the last words still read through it. The others would hide words.
- **Nothing on the list moves for an effect.** The seal's press and the drum shook the quest's words at first ("causes the whole quest row to
  shake up and down"). What lands beside the title lands before the buttons on its row, also another add-on's.
- **Coastline was taken out** on 26 Dec 2026, before it was ever released. Whoever tried it has none.
- **Spyglass and Undiscovered require zone maps** (26 Dec 2026): both are the zone's map, seen through a glass or coming to light in places, so with the map behind the quests
  off they stood there as pieces of a map in the middle of nothing. Their pictures are greyed out then and say "Requires zone maps turned on" under the mouse, with a link, "Turn them
  on", that switches the maps on and picks the effect in one click (picked over one that only led to the maps). One that was chosen waits, and is back with the maps. The same day Pin drop too: the map lights up round its pin.
- **Spirit wolf and White stag are as tall as the quest they run along** (26 Dec 2026), 26 at the least and never larger than they were: they ran over the quests above ("they seem
  to be really big"). A smaller one's legs go faster, as a small animal's do; the stag's leap less so, as that looked "a little bit sped up".
- **Spyglass stays on its own zone's map,** and its lens doesn't wait there once another effect is picked.
- **The foot of the list is flush with the border** where it ends with a zone's heading, at every corner size, padding and thickness.
- **With nothing round the list** the ground behind the quests and the headings' join: the world showed between them as a gap.
- **Nothing moves in combat:** what is behind the quests fades out, what plays on a quest ends.
- **Effects play whatever Animation speed is, Off too** (30 Dec 2026, the user's word). Off held them still until then, and the settings wouldn't let one be chosen. "The animations setting is
  only really for like the chevron and stuff like that there in terms of like opening and closing, really"; a background or focus effect is the player's "own prerogative". So that
  setting rules how the tracker itself feels: arrows turning, zones and the list opening, closing, gliding and fading, and the light of a quest under the mouse, which is there and gone at once with Off
  as before ("can still operate as it does today"). An effect is turned off by choosing None.
- **It plays when the focus changes,** not on the quest that was in focus as you came, or twice for one click. For 3 seconds after a loading screen nothing plays, as the game gives the focus back
  then. Until 26 Dec 2026 that wait came after each change of module too, and the first clicks there did nothing.
- **Where the pictures come from:** the gryphon, kodo, wolf, windmill, kite, feather, nightsaber, stag, butterflies, fish and lily are the game's own models drawn flat, the
  seals and map ping are game files used by number. The compass and the pin are drawn for this. The sources are in
  `tools/art-src/effects`, lossless; the films the pick was made from had been squeezed too hard, which showed.

### Every effect in Framed, the ones on a quest in Original (26 Dec 2026)
Asked for: "is it possible to make every focus effect and background effect usable by any module?" All 32 were drawn in all five modules. Picked: "the framed can make use of
all of them. Along with all of the focus effects. But for original, they can only make use of all of the focus effects ... Do not allow the other ones to have each other's."

- **Framed has every effect,** and all of them looked right in it. **Original has every one on a focused quest,** and none behind the list: with nothing under them, eight of the sixteen
  were lost over the world or stood there as a box (Compass, Coastline, Gryphon, Undiscovered, Distant thunder, Prairie grass, Temple pond, Nightsaber), and five more were so-so.
- **The themes keep their own,** so that each stays an idea of its own. In another's the worst clashed: Gryphon and Windmill in Darnassus, Temple pond in Adventurer, Violet boughs and
  Portal in Adventurer and Thunder Bluff.
- **None is what both start with,** so nobody's tracker changes. Framed needs a border or a background for one behind the list, and the setting says so.
- **Map ping and Level up are gold in both,** as in Adventurer.
- **Known:** Lightning, White stag, Portal and Level up are bright for a moment on Original over snow.

## Themes you can change (24 Dec 2026)
This comes before what is below, where a theme still lay over the player's settings and greyed out the ones it decided.
Asked for: themes that are "more customizable in a very user-friendly way", since with Moonglow on "I can't actually change
the text colors anymore", and "better ways to have the background being a background". Then: "Make sure performance does not
take a hit." Picked from pictures: **click a part of a small tracker to change it, with the backgrounds beside it.**

- **A theme is a starting point.** Everything in it can be changed, each theme remembers its own changes, and all of them or any
  one can be put back; Undo (the settings window's own) brings them back until they are saved. A theme's picture shows it as
  the player has it. How the page is laid out: `settings.md`.
- **The first time a theme is chosen it takes over from Original** what it has no say in: the Background and the Border being
  on or off, the sizes round them, and the colours of finished and untracked quests and of the search. From then on neither
  changes the other.
- **After the update a tracker looks as it did, but for what went:** the corner flourishes and the crest, and an untracked marker
  and icon in two colours. Those share one now: the one the player had changed, or the marker's if they had changed both.
- **Every choice goes with every theme:** the silver border and the moon icons with Original, bronze with Moonglow.
- **Colours that belong together move together:** a changed zone colour brings its shade and the line under it along, a bar's
  colour both its ends.
- **Backgrounds** have None first and are tried behind the page's tracker by pointing at them. (One line of them at first; in
  sets by theme since the page's redesign, `settings.md`.) **Strength** fades
  the picture itself. Darkness, as before, is how dark the panel under it is, which never made a picture quieter.
- **Gone for good:** the border's corner flourishes and crest. The border is now five pictures and a thickness. Rounded corners
  and their size are one slider (0 is square), and untracked quests have one colour for their marker and icon.

Shown and not picked: every colour open in one long list; changing colours on the tracker itself; one wall of background
pictures; the player's quests on every one of them.

## Moonglow (22 Dec 2026, gone since 24 Dec)
Playground: https://claude.ai/artifact/BfxGntji3gnYbcgap6UtCq. Asked for: a Moonglow that is subtle, after the
experimental background of that name was too much. It had to cover every part (zones, goals, bars, icons) with the
background and border on or off. Picked over three rounds:

- **An option, not the new look.** Original stays the default and draws exactly what it drew before. A theme is laid over
  the player's settings and changes none of them, so Original brings their colours, border and icons back. It never turns
  the Background or the Border on or off.
- **On its own page after General** (now Theme & background, with the border: `settings.md`). The Experimental section it
  replaces is gone. Settings a theme decides are
  greyed out where they are, and say so. Reset colours leaves the hidden ones alone.
- **Colour:** silver. Aqua, sage and violet were tried.
- **Zones:** the one you're in is lit, the rest in shade; a line that thins to nothing. Header: a fine line.
- **Quest names:** the game's difficulty colours, softened. Finished quests keep the player's colour (the game's green):
  a softer green was too close to an easy quest's.
- **Goals:** the game's dash, in the colour of the words (a dot was tried in the game and dropped); the count brighter than its words; a finished goal is the game's tick with faded words.
- **Text edge:** outline, so it reads with no background. Since a choice (below).
- **Bars:** brighten along their length to a white tip.
- **Icons:** three silver dots; a full moon behind them on the quest you focus. Gold is only for the "?": ready to hand
  in.
- **Border:** plain silver, thick. Rejected: ripples, woven, and the thin line.
- **Background:** star dust at 84% darkness, a few stars at 60% brightness, one falling every 5 seconds or so. Stars stay
  off the words, and everything holds still in combat and with Animation speed on
  None. It has since become one of 17 (below).
- **People with the experimental background showing** move to the theme, with the darkness they had chosen, if any. With
  Background off nobody could see it, so they stay on Original.

Left out of the build: the soft light round lit words, which the game's text can't do. Segmented bars have the colours but
not the sheen.

## Moving backgrounds (22 Dec 2026; all gone since 27 Dec 2026)
Same playground (its fourth round). Asked for: more moving backgrounds, with "a bit more of a moon glow", and some for
Original too. Picked: **all of them, as settings, for both looks.**

- Eight warm ones made for Original (Plain dark, Embers, Firelight, Golden light, Gold dust, Fireflies, Sunset, Autumn
  leaves) and nine night ones made for Moonglow (Star dust, Milky Way, Elune's moon, Northern lights, Moonlit clouds,
  Turning sky, Moonwell, Wisps, Soft snow). Either look can use any, and each remembers its own, so trying a theme never
  changes Original's.
- **Seven are gone since 26 Dec 2026,** the user's pick: Fireflies, Gold dust, Sunset, Firelight, Milky Way, Wisps and Northern lights. Left: Plain dark, Embers, Golden light,
  Autumn leaves, Star dust, Elune's moon, Turning sky, Moonlit clouds, Moonwell and Soft snow. **The other nine went on 27 Dec** (Charcoal, and only plain backgrounds).
- **Defaults are what each had:** Plain dark in Original, Star dust in Moonglow.
- They sit under the themes as cards; the one under the mouse moves. Choosing one turns Background on, since nothing
  would show otherwise. Choosing a theme still never does.
- **Background movement:** Still, Slow, Normal or Lively. Combat holds everything where it is.
- **Darkness** is kept apart for Plain dark (60%) and for pictures (84%), which are hard to read over at less.

## Text edge (22 Dec 2026)
Asked for: a choice of shadow, outline or "whatever the default was with the original", since Moonglow's outline is
different from Original's text. **Three, for both looks, each remembering its own:** Game default (Blizzard's thin shadow;
Original's default), Deep shadow, and Outline (Moonglow's default). It covers every word of the list but the number in a
Solid party badge, which is dark on light, and the "untracked" chip's, which has its own ground.

- Under the themes, as cards with a quest and a goal in the player's colours over open ground, where an edge counts.
- **Deep shadow** is the game's own, half as far out again. At twice as far the letters looked doubled over bright ground.
- **Bold zone headings** (Original only) are made with a shadow in the heading's colour, so they win over a deep shadow
  and wait while there is an outline.
- **The title bar and the zone headings have their own** (26 Dec 2026): "the same kind of text shadow options ... as we do have for quest text for all
  themes". The same three, on the page of each, in every module. Both start with a **deep shadow** everywhere ("make the default for both ... deep shadow"); an outline chosen
  for all of it before stays on all of it (schema 27). It is in the card of the title's style and colour, not one of its own. **Its pictures are only the words, on
  a plain grey** ("a neutral background, which best shows it"): what stands behind them is in the preview already. The game's own is called Light shadow, no longer Default.

## Hovering a quest (22 Dec 2026)
Asked for: to see which quest the mouse is on. Four styles to choose from, on the Quest style page since it isn't part of a
theme: **Brighter words** (as before, and the default until 26 Dec 2026), **Lit edge**, **Soft band** and **Card**. Gold in Original,
moonlight in Moonglow. **Quests only:** zone names were tried with it and are "okay as they are".

The mouse can be anywhere on the quest, its goals and bars included (title only was tried in the game, and felt broken).
This goes for every style, and so do clicks: left opens the quest, right its menu, anywhere it lights up. Tooltips stay
with the title. The price: the goals no longer let those two buttons through to the world behind them, as the title never
did (turning the camera has to start beside the list). The mouse's other buttons still go through.

**More room round the quest (26 Dec 2026).** Asked for: a highlight with "a bit of padding like above and below it", with no layout shift and
without the mouse's own area growing. The light goes as far as there is room (`T.HoverReach`): halfway to the next quest, 6 units at most and
the old 2 at least, clear of the zones' names. A fixed 6 was drawn too: in tight lists it ran
through the neighbours' words. Original on its Comfortable and Compact spacing has no more room than before, so there it looks the same.

**Card is what every module starts with (26 Dec 2026).** Asked for: "make all themes and modules use the hover style of card as its default", and
whether players with a setting of their own would have trouble. Versions 1.0.0 to 1.1.1 wrote "brighter text" into everybody's saved settings,
so the file doesn't tell who picked it from who never looked. Nobody's own tracker changes, and what they never used comes as it does for all:
- a new player has Card in all five;
- who comes from 1.1.1 with brighter text keeps it on the tracker they have (Original, or Framed when theirs had a border or a background), and has
  Card in the other modules. So does who comes from before 1.0.0, where there was no choice;
- Lit edge, Soft band or Card can only have been picked: it is so in every module;
- Reset this module gives the card, and Undo what was there before, until it is saved.

Turned down: moving everybody to the card (it would change it for those who did pick brighter text), and brighter text in every module of everybody
from 1.1.1 (they would never see the card, and each module would say they had changed it).

**The whole card is the quest (26 Dec 2026).** Asked for: "everywhere that's encapsulated by the hover area, could that also be the clickable area of
a quest". It lights up, and takes the clicks, wherever its light goes: the margins, round the icon and to the right edge (`T.FitMouse`), in every
style. Two quests too close for that share the space between them, and a zone's name keeps all of its own. On the icon, the item, the party badge and
Spoken's button the quest stays lit; they keep their own clicks and tooltips. The tooltip of the quest is still the title's.

In a theme the light went one unit past the last words, and its lower line ran through the tails of their letters. It goes two now unless the quest
below is focused, whose larger icon needs the room (`T.HoverBelow`).

**No flicker down the list (26 Dec 2026).** The user: "whenever we're like scrolling or like we're hovering over and we're kind of going down a list of quests quite
quickly. It's very flickery", wanted "much smoother and more pleasant". The cause is the card's outline: it changes the picture some twenty times as much as the fill does, so a
run down the list was thin bright lines popping on and off in boxes of all heights. No timing helps that.
- The soft light and the brighter words are there at once, whole, on every quest the mouse passes. It goes in 0.12 seconds.
- The bright lines (the card's outline, the bar of Lit edge) come where the mouse has rested for 0.08 seconds and the list stands still.
- Without a background a card's fill is stronger than it was (0.18, not 0.112), to be seen without its outline.
- A quest's tooltip waits until the mouse has rested on its title for 0.15 seconds.
- It fades in a fight too, since nothing moves. Animation speed Off turns the waits and fades off, so there is no setting for it.

Tried in the game and turned down: soft fades (in 0.14 seconds, slow at first, out in 0.28): "things are constantly just like not getting a full shot". Tried by hand on
a page with the outline on every quest: at once, at once with a short fade behind, one light that slides; all still "jittering around ... flickering".

Shown and not picked: an underline, a glow behind the title, a ring or glow on the quest's icon, a flash on clicking,
fading the other quests.

## Towns have their zone's map (26 Dec 2026)
The user, of Clean Quest Log's Booty Bay fix: "see whether we need to kind of take any inspiration from it", then "Add and copy in". Booty Bay had its map already,
from our own list (`INSIDE` in `Core/ZoneArt.lua`), not Questie's. The log's list had 28 towns more (Everlook, Theramore Isle, Kargath ...): added, with their names in
every language (`tools/zone_names.py`), so 5 KB of Lua more. The game's own data has each in the same zone.

## Battlegrounds and new dungeons have a picture (26 Dec 2026)
"Do you have like Alterac Valley and all the PvP battleground art ... that the clean quest log uses", then "Add them". On headings and behind quests, with the zone maps' switches and strengths.

- **Every one that the game has a picture of:** Alterac Valley, Warsong Gulch, Arathi Basin, Darkspear Islands, Battle for Gilneas, City of Dalaran, Ruins of Lordaeron, The Hall of Thanes and
  Excavation Site: Wetlands. Onyxia's Lair has herself in the place of Dustwallow's map.
- **Seven are copies of ours** (`Media/ZonePictures.blp`, a quarter of a megabyte, so the limit on pictures went to 15.7 MB): the game has them as whole loading screens only, which are rough drawn this small.
- **Dungeons that aren't open yet** (The Drowned City, The Shaper's Terrace, Krol'dok Stronghold, Archimonde's Fall, The Barrow Deeps) have the Adventure Guide's picture for a dungeon with none:
  Blizzard keeps their loading screens locked. Give each its own once they open.
- **Ruins of Lordaeron** is two places, one of them in Tirisfal Glades: both have the picture.

## Original's maps reach up to the line above (26 Dec 2026)
"Why is it that our zone maps don't reach the top here ... for the original theme? But yet they do for ... framed and all the other themes." There a map fills a heading's band; in Original it went 10 units over
the name at any spacing and thinned out over more than half of its height, so between two closed zones a dark strip was left. It fills that room now, from line to line. Below a zone's quests there is no line:
there it goes 10 units up, as before, with a shorter soft end. **60% and 25%** once switched on, as in every other module (it was 80% and 65%); schema 23 moves those who still had the old start.

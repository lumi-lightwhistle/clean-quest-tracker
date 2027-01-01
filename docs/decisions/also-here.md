# Decisions: quests from other zones ("Also here")

## Under your zone, after a thin line (26 to 28 Dec 2026)
Asked for: "you're in a zone, right? And you have a quest for there, but it might not be in that zone in the tracker because the quest is associated with like another zone". Picked from pictures: "B5B is fine",
in the themes with "the words also here the same color as what the quest text is in the title bar as default"; for dungeon quests that aren't finished: "Leave them out"; then "build it".

- **They come under the zone you're in, after its own quests,** and leave their own heading, whose count goes down (at none it goes). They keep the sort order among themselves.
- **"Also here" once, over the first of them:** centred, a size smaller than the quests, a thin line at each side, full beside the words and gone at the list's edges. Colours: next heading. With no quests of the zone's own there is no line: there is nothing to tell them from.
- **No name of the other zone.** A new player reads "Stratholme" under a quest in Western Plaguelands as one more thing to work out.
- **They stay until you leave the zone,** also when their goal there is done: nothing moves away under your eyes.
- **Dungeon quests stay under their dungeon until they are finished,** then come to the zone they are handed in. Inside a dungeon, raid or battleground nothing comes in.
- **They count as your zone's while they are there:** they fold with it, and Track zone and Untrack zone in its right-click menu take them in.
- **In a city, all on its map counts as in the city** ("Fix the cities", 28 Dec 2026): the game gives hand-ins at the edge of Thunder Bluff and Darnassus to Mulgore and Teldrassil. Elsewhere
  the game's border decides, but for the next line: counting a band round it as yours too would find a few more and list far more in the wrong zone.
- **At a border the quest log decides** (1 Jan 2027; seen in Westfall: "you're showing me ... deliveries to Sven and the totem of affliction, but they're in Duskwood"). The game's border is off by up to 200 yards, so a
  quest stays under its own heading when that zone is within 200 yards of its place. Measured on 5,519 hand-ins: 98 that the log has right were listed next door, now 1 (Thunder Bluff's edge, the cities' rule);
  23 that are really over the border stay under their own heading instead (the Bulwark's, for one). Turned down: staying whenever its own zone's map shows the place too, which keeps 84 back.
  Still open: a quest filed under no zone near (a class, a city, a dungeon) goes by the game's border, right or wrong.
- **From the game alone,** no other add-on needed: `Tracker/TrackerHere.lua`; what the game answers is in `docs/agents/quirks.md`.
- Where its setting is: `settings.md`.

Shown and not picked: the zone's name small under or beside each title; a heading or panel of its own; the words at the left; no line, only the words; a mark on the icon.

## Off-white words, a golden line that tapers (30 Dec 2026)
Asked for: "for original and framed, it's a little bit too off-white, and for adventurer, it's a little bit too yellow"; then "I like having the color of the text not match the divider"; "make the thick part an extra
pixel bigger"; "an off-white that works well with the ... golden divider". Picked from pictures: **K**, cream; seen in the game: "It just kind of looks out of place against everything else that I have. Is it possible
just to go with like a type of white?", "or an off-white. But not gray".

- **Original, Framed and Adventurer: words in the quest numbers' off-white (ede6d6), the line in the zone names' bronze;** both follow those settings. The grey there was cold beside the gold; in Adventurer the words were lost among
  the yellow quest titles.
- **Thunder Bluff and Darnassus keep their title's pale colour** for both.
- **In all five the line is one screen pixel thicker beside the words;** that pixel fades out over the inner half.

Turned down: words and line in one colour (bronze, soft bronze, sand, copper, steel blue), as it reads as one stripe; bronze words with a darker line; cream; parchment (near the grey objectives); any grey.

**Nothing to click:** the words have a tooltip that says what they are. A click on them opened the setting until 30 Dec 2026, which the user hadn't been told of: "Remove that functionality".

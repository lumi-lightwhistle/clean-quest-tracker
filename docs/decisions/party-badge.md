# Decisions: the party badge and the untracked tag

## The number holds still (31 Dec 2026)
Asked for: the number goes up and down when you change zones though nobody takes or hands in a quest; "I just want the best possible, most stable version of
this", in both add-ons (Clean Quest Log: its `docs/decisions/party.md`). Not seen in the game, nor with a real party.
- Cause: the game most likely knows only the quests of members near you, and says no of the others just as it does of somebody who isn't on it (`quirks.md`).
  A member counted when any source said yes, and every no was believed: so three on a quest became none in the next zone, and three again on the way back.
- What was last known of a member is kept, and only news changes it (`OnQuest`, `Tracker/Party.lua`): the game's yes; its no once that has held for 3 seconds with
  them in sight (somebody coming or going can be in sight while the game hasn't got their quests); Questie hearing of a quest it hadn't, or losing one it had. Somebody far away isn't news, nor is your loading screen.
- The party is looked at once a second in a group (`P.Watch`), in a fight, with zones folded and with the list rolled up too: what a member has is learnt while
  they are near. Nothing is kept over a `/reload`.
- Two sources, not four: the old `IsUnitOnQuest(logIndex, unit)` doesn't exist on Forever, and the party-progress data knows the same members as the game's own
  answer. The hover still reads goals from it.
- No messages of our own between players: that is what Questie's are for.
- Known limits: somebody far away without Questie who hands a quest in stays counted until you meet; and Questie forgets everybody when you
  leave any group, an instance's too, so far members can drop out of the count then until it hears of them again or you meet.

## You are in it too, and more room (30 Dec 2026)
Asked for: "show your own progression", other colours for "the objective name and the count of the objective", and other padding "around the card and the
names within it". Built and seen in the game 30 Dec 2026 ("Looks good"), with made-up members only.

Picked from pictures: **A, You first, by your own name (A2)**, **3, Count by how far**, **E, Even**.
- You stand first, with your name in your class's colour and your own goals, only when somebody else is on the quest: with nobody there is still no card.
  The badge's number stays the others' alone.
- Goals are near white, and their count goes from red (none) over yellow (half) to green (`HEAT` in `Tracker/Party.lua`). Done goals are a softer green than before.
  "Ready for turn-in" and "Progress shows when they're nearby" keep their colours.
- The clear space is the same at the top, the foot and the left (20 pixels on a 4K screen, where it was 12, 15 and 18), and nearly the same on both sides of the
  line between two people (`LOOK` in `Tracker/PartyTooltip.lua`).

Not picked: yours last, yours beside each of theirs ("4/15  you 9"), the word "You", a card with only you; white with gold counts, grey with white counts; more
room still (Roomy) or less (Snug).

## The number closer to the word (28 Dec 2026)
Asked for: "a good bit of space" between "Party" and the number, to be tidied up. Two causes: the gap itself was wide, and every digit of the game's
font has the same room, in which a thin "1" leaves a quarter of its size clear, so it looked further off still.

Done: a gap about half as wide (beside the person too), a "1" as close as the other numbers, and what it leaves over shared between both ends of
the badge (`SHARES` and `THIN` in `Tracker/Party.lua`). Split's gold part ends closer to its word. Every count still gives a badge of the same
width, so the badges line up from quest to quest.

## The quest icons' finish (27 Dec 2026)
Asked for: the untracked tag didn't match the blue of the quest icon at the left. The hue was the same; the tag's word was some 40% brighter than the
icon's dots, its line flat and its middle see-through, where the icon has a shaded ring and a nearly black centre.

Picked: **1, Like the icon**, for the untracked chip and eye, and **b, the same finish in its own colour** for the party badge. Both have a nearly black centre
and an outline that darkens downwards (`T.DrawPill`), and the untracked word has the dots' blue. Each badge style keeps its character: Pill gold, Dark chip
a quiet grey line, Solid filled with gold, Split half gold. Plain has no shape, so nothing changed.
**Teal rim:** its teal line looked harsh with hard ends. Picked: 2, the outline turns from gold to teal downwards, round the ends too. Not picked: 1, the line
fading out to its sides. The light on a badge under the mouse has the round ends too; it was a square.

Not picked for the untracked tag: 2 Deep blue, 3 See-through, 4 Solid; nor a, the badge as it was.

## Who is on it, and how far they are (29 Dec 2026)
Asked for: the tooltip was "a pretty complicated UI"; show "just ... the ones who are currently on the quest, not including myself, and what the
objectives are below them". Gone: the quest's name, your own progress, "On quest: 1/4", "Not on this quest" and "Click to share" (the click still
shares; Settings says so). The same list stands beside a quest whose title is hovered, where it was the game's own; with nobody else on the quest there is none.
- First name and surname in the class's colour, under them their goals, white, green once done; all done: "Ready for turn-in" alone, as in Clean
  Quest Log; nothing known: "Progress shows when they're nearby".
- The look, asked for the same day ("more interesting ... more distinct in terms of like each player and their second name ... section each bit ... keep it
  clean"). Picked from pictures: **D, Name on a band**: the name, with the class's icon, on a band of the class's colour that fades out to the right
  (`Tracker/PartyTooltip.lua`). Not picked: A, class icon and a thin line between; B, a line of class colour down the side; C, a card each; E, faces.
- Seen in the game, "too much space in between each section"; "more tidy and easy to read ... font sizes from what Questie's one by default does" (30 Dec 2026;
  Questie: names 12, goals 10, 4 between quests). Picked: **1, Tighter**: names as large as the goals (12 each), slimmer and stronger bands, 3 between members; with
  the count right after the goal ("Gnoll Paw 4/15"), "not at the far right". Not picked: 2, counts in a column at the right edge; 3, Questie's sizes; 4, no bands.
- Redrawn the same day after two large rounds ("absolutely everything, redesign from the board"), then: "I want something simple like what we have today ... like 3
  [faces], but without the avatars ... objective in like a soft off-white with the counts in like a white". Picked: **A, Thin line**, in place of the band: the
  name (13) in the class's colour, the goals (12) under it, a thin line between members, no icon. Goals off-white with a white count, done ones one quieter green,
  "Ready for turn-in" the only bright green. On the band the class's colour on itself was too faint to read for five classes of nine; shaman and warlock are
  lighter here for the same reason. Not picked: only space between, the band with white names; counts in gold, goals in sand, grey, white or gold; done goals
  grey with a tick. Turned down, not to be offered again: names left of a line with the goals at the right, nameplates, faces ("too much space"), a box each,
  a table, the quest page's parchment.
- The game's words and counts for members close by, Questie's counts at any distance (`P.People` in `Tracker/Party.lua`).
- The number is asked for along with the tooltip, so the two always agree, and it follows during a fight too. A quest that nobody was on when
  the fight began gets its badge after it: that moves the quest's name, which can't be done with a quest item button on screen.

## Level, and round ends (27 Dec 2026)
Asked for: the party tag wasn't level with the untracked one, and its corners looked strange. The badge stood on the middle of the name, the others
one unit under the quest's top, some 4 screen pixels lower; and the Pill's picture, cut for a taller badge, was squashed.

Picked: **A, Round ends**, for our own two tags only. The badge (all six styles) and the untracked chip and eye are one shape, a true half circle at each end,
with one height that follows the quest name's size, one middle, the same gap between them and one right edge (`Tracker/TrackerTags.lua`).
**Spoken's play button keeps its own look and size:** it is another add-on's. Only its place is ours, level with the rest.

Not picked: B, the same small corner on every tag; C, lined up only.

## Smaller, and in step with the text (26 Dec 2026)
Asked for: the badge "smaller to the point that it sits more comfortably with inside the quest area and is not as big", in general, with the
person and with the word. It was 18 units high beside a name of 13, at every text size, and began right on the hover card's own line.

Picked: **1, Less padding**. Only the empty space went: at text size 13 the box is about 29 by 15 where it was 35 by 18, and the number is as
large as it was. Every measure is a share of the quest name's own size (`SHARES` in `Tracker/Party.lua`), so it is in proportion at text size
10 and at 20. Only the corners keep the size they are drawn at, so at the largest text the Pill's ends are a little less round. It stands on the middle of the name's first line, on whole screen pixels. All six styles have the same size.

Not picked: 2, as tall as the name (26 by 12), 3, as tall as its capitals (21 by 10), and 4, as 2 without an outline.

The light behind a hovered quest got more room in the same round: `themes.md`, Hovering a quest.

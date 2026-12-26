# Decisions: Original's own title section

Asked for on 26 Dec 2026: "options there that are subtle the way it is currently", "a lot of ideas", for players who like Original and won't move to another
module. Eight rounds of pictures; built the same day ("None, build the rest"). In code: `UI/FrameTitle.lua`; its shapes: `tools/title_styles.py`.

- **Line is what everyone starts with: the game's own line, polished** ("we don't change anything, but we just try and enhance what it is currently"). Same place and
  length; a brighter edge along it, a fuller shade behind the word, clean ends that match, and a faint warm light on it. "I like D, but can we make the warm light more
  subtle?": a third as strong (**D2**). "D2 is the new default, so it should replace today's line for everybody": the game's picture isn't drawn any more, on Framed with
  nothing round it neither. The other styles are choices beside it (Title bar page, Title style, Original only).
- **Short line:** 120 wide under the word; it runs out to the full width under the mouse, and while the list is scrolled.
- **Band:** an even ground under the title with a line at its foot, and a shade below.
- **Scroll:** the stone of the game's Collections window between two rods, lighter behind the word. It fades out before the rods' knobs, and both ends match.
- **Pressed:** the same stone in a shallow hollow as wide as the list.
- **Thirteen colours for the last three** (Title background): Natural, Dark, Light, Brown, Bronze, Charcoal, Slate, Night blue, Teal, Moss, Wine, Plum, and Faction, which
  follows the character's side. Each style keeps its own, and each starts on Dark. The colours open by themselves under the style; with the two lines the setting is dimmed and says why.
- **The title is always in the middle, never at the left;** the word stays gold and the icons keep their colours, whatever is behind them.
- **A list that is scrolled gets a shade from the title,** in every style.
- **A count of all quests in the log, tracked or not ("23/40"), at the right in every module,** on for everyone; the switch is under Tracker settings. It makes way for the
  buttons and the search box, is orange with two places left and red when the log is full, and isn't drawn where it would touch the title.
- **In the three themes the count has the colour of the title and a gentle shadow** (26 Dec 2026): on their pictures it was hard to read. Framed and Original "could probably do
  without it". Wanted "gentle, like almost like the user doesn't know it's there": a light shade that grows slowly from 40 units before the number to its end, half dark at most,
  and a faint soft edge round the figures, which keeps red readable on Adventurer's map. Shorter shades as dark as the first were "even more harsh": steeper. One switch for both, Quest count
  shadow, beside Quest count, on from the start and only there in a theme. The orange is deeper than it was (ff9632): beside a gold title the old one looked the same. Not picked: an
  outline, a box, a corner of its own, the count beside the word, larger figures.
- **Original has no border and no background, not as settings either:** that is what Framed is for. Whoever had one on Original is on Framed after the update, looking the same: a background
  without a border stays that, and a border can be put on it (schema 15); with a Framed of their own, that stays as it is and Original loses its border and background.

Not picked: brown parchment scrolls ("I hate the backgrounds"), curved and worn ends, bright blue, a word or icons in another colour, titles at the left, soft-ended Pressed,
the word cut into the ground, and an Engraved style without a background (eight ways drawn).

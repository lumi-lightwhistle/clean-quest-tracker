# Decisions: the party badge

## Smaller, and in step with the text (26 Dec 2026)
Asked for: the badge "smaller to the point that it sits more comfortably with inside the quest area and is not as big", in general, with the
person and with the word. It was 18 units high beside a name of 13, at every text size, and began right on the hover card's own line.

Picked: **1, Less padding**. Only the empty space went: at text size 13 the box is about 29 by 15 where it was 35 by 18, and the number is as
large as it was. Every measure is a share of the quest name's own size (`SHARES` in `Tracker/Party.lua`), so it is in proportion at text size
10 and at 20. Only the corners keep the size they are drawn at, so at the largest text the Pill's ends are a little less round. It stands on the middle of the name's first line, on whole screen pixels. All six styles have the same size.

Not picked: 2, as tall as the name (26 by 12), 3, as tall as its capitals (21 by 10), and 4, as 2 without an outline.

The light behind a hovered quest got more room in the same round: `themes.md`, Hovering a quest.

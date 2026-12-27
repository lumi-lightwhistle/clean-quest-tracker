# Decisions: icons

## The add-on's own icon (27 Dec 2026)
**Quill and needle**, a pair with Clean Quest Log: a thin aged-brass square with cut corners, stitched leather in it and a brass compass
ring with four points. Here the leather is green and the compass needle lies across the ring; Clean Quest Log's is blue, with a cream
quill on the same slant. The user: "Q should be the design language we go for". It replaced the bookmark and two lines, which both had.

- Painted like the game's own item icons (seen as a reference, nothing copied): real, worn materials, one clear thing inside, a border and
  a background. Turned down: smooth, glossy, rounded icons ("plastic ... Play-Doh") and a gold "!" set into a compass ("cartoonish").
- `tools/make_icon.py` makes every size from `tools/art-src/addon-icon.webp`. `docs/icon-400.png` is CurseForge's picture, put there by
  hand. Change one add-on's icon only together with the other's; the rest of the story is in Clean Quest Log's `docs/decisions/readme.md`.

## The title bar's buttons (26 Dec 2026)
Asked for: better title bars and icons, then: "Add in our choices there as choices so the user can actually select their iconography then for each of the themes."
Three sets to choose from on the Title bar page, and every module keeps its own choice. Each set has the module's own colours; Framed's are Original's.
- **Every icon is as large as the flat gold one it took the place of,** in all three sets: its bright part is, and the thin dark edge lies outside that (26 Dec 2026, "they should all
  remain at their original size, technically, despite the new look"). First they were up to a fifth larger.
- **Polished,** what everybody starts with, in place of the flat gold ones and the game's own minimise button: the same signs with light from above, a dark edge and a shadow.
- **Soft:** rounder, with a small mark of the module's own in the middle of some (a compass star, a green light, a crescent). "Whenever I mean soft, I mean like each theme has its own soft variant."
- **Running colours:** one colour runs into another from the top left to the bottom right.
- **A button lights up** under the mouse, and stays lit while what it turns on is on (the pin, focus mode, unlocked). There is no square behind it any more.
- **Each choice shows only its icons,** on the plain dark ground the quest icons have, all three in one row. Whole title bars were "too much visually".
- **Not picked, and not to come back:** quiet colours, small emblems, painted and carved ones, ones made of the theme's things ("terrible ... way too garish"), and a second round
  by designers who had seen none of it ("even worse icons than before"). No new shapes: the signs are the ones the bar had.


## Clean's focused icon (24 Dec 2026)
Asked for: something other than the brown dots on cream. Picked: **soft gold with near-black dots** (centre `f2d67c` to
`d0a038`, dots `1a1005`), as Clean's standard look wherever Clean is used. The ring, the glow and the yellow "?" stay as
they were, and so do Blizzard's and Glyph only (its dots are still brown).

With Thunder Bluff on it is **sage** instead (`bccb9c` to `86a67e`, dots `0a3a3c`).

Shown and not picked: the same cream made darker, a deep gold with black dots, and a dark centre with pale dots.

## Three quest icons, the same in every module (26 Dec 2026)
Blizzard's, Clean and Glyph only. The themes had one each of their own for two days (Compass, Floating stones, Moon and wisp; before them Horns, Full moon and others). **All of those are gone, and the
question is closed:** "I just think the whole thing is too much. I just want to use blizzards and mine, which is the clean one ... Any more ... trying to design stuff for these glyphs and all is too much
of a pain". Don't offer new ones.

- **Adventurer, Thunder Bluff and Darnassus start with Clean.** Original and Framed keep what the player has there. The three themes' saved icon was let go of in schema 20, so that all of them have Clean.
- **The focus effects draw whichever icon is in use** (Coin flip flips it) or go round it, so none needed changing: all of them were looked at with Clean.
- **Quest spacing is what the slider says in every module, whatever the icons are:** "make the themes match original and framed". The own icons had needed more room than that, and the list grew when you chose
  one; that was where it became too much. Nothing in the add-on makes room for an icon any more.
- **Clean's dots and "?" stay as big as they became for the themes' icons** (25 Dec 2026): "the question mark icon is really small and hard to see". The "?" is 1.2 times what it was, the ring thinner inwards, the outline the same.
- The pictures, their sources and how they were made are in the design library (`2026-12-25-theme-icons`) and in git (605e74d).

## The light round a focused icon is whole (26 Dec 2026)
"the background glow seems to get cut off on the left hand side". With no border and no background it ended in a straight line where the list does: at the left, and also over the first quest of a list
without zones and under the last quest. Now it goes as far as it is drawn, at any icon size. Neither the light nor the icon changed. Inside a border or on a background it still ends at the edge, faint by then.

## An untracked quest you focus (24 Dec 2026)
**All blue, with no small dot in the corner,** since the blue says it already: a lit blue centre, very dark dots, a blue
glow. All of it follows the Untracked quests colour. It came to Clean with the soft gold (1.1.0), and right after to
Blizzard's and Glyph only: "we need to do the same". For Blizzard's that is the game's own focused art, greyed
and tinted as its unfocused one already was; a tracked quest's icon is never touched. (Moonglow kept its silver moon
with the dot until it went: `themes.md`.)

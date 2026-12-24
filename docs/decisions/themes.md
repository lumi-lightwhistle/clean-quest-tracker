# Decisions: themes, backgrounds and hover

## Themes you can change (24 Dec 2026)
This comes before what is below, where a theme still lay over the player's settings and greyed out the ones it decided.
Asked for: themes that are "more customizable in a very user-friendly way", since with Moonglow on "I can't actually change
the text colors anymore", and "better ways to have the background being a background". Then: "Make sure performance does not
take a hit." Picked from pictures: **click a part of a small tracker to change it, with the backgrounds beside it.**

- **A theme is a starting point.** Everything in it can be changed, each theme remembers its own changes, and all of them or any
  one can be put back; Undo (the settings window's own) brings them back until the next change. A theme's picture shows it as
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

## Moonglow (22 Dec 2026)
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

## Moving backgrounds (22 Dec 2026)
Same playground (its fourth round). Asked for: more moving backgrounds, with "a bit more of a moon glow", and some for
Original too. Picked: **all of them, as settings, for both looks.**

- Eight warm ones made for Original (Plain dark, Embers, Firelight, Golden light, Gold dust, Fireflies, Sunset, Autumn
  leaves) and nine night ones made for Moonglow (Star dust, Milky Way, Elune's moon, Northern lights, Moonlit clouds,
  Turning sky, Moonwell, Wisps, Soft snow). Either look can use any, and each remembers its own, so trying a theme never
  changes Original's.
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

## Hovering a quest (22 Dec 2026)
Asked for: to see which quest the mouse is on. Four styles to choose from, on the Quest style page since it isn't part of a
theme: **Brighter words** (as before, and the default), **Lit edge**, **Soft band** and **Card**. Gold in Original,
moonlight in Moonglow. **Quests only:** zone names were tried with it and are "okay as they are".

The mouse can be anywhere on the quest, its goals and bars included (title only was tried in the game, and felt broken).
This goes for every style, and so do clicks: left opens the quest, right its menu, anywhere it lights up. Tooltips stay
with the title. The price: the goals no longer let those two buttons through to the world behind them, as the title never
did (turning the camera has to start beside the list). The mouse's other buttons still go through.

Shown and not picked: an underline, a glow behind the title, a ring or glow on the quest's icon, a flash on clicking,
fading the other quests.

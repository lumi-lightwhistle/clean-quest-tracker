# Decisions: the messenger

## A creature brings the news (28 Dec 2026)
Asked for: "some sort of like animation to play on the actual quest tracker itself ... like maybe like an owl ... animate fly in and like perch itself ... and it does like a wee like speech bubble", once for each update
with something new, "super smooth", one for every look and none for a single theme. Films of five were shown: an owl, a kobold, a chicken, a gryphon and a goblin. **All five picked, to take turns** ("I would like all
of them to be available"), the owl built first: "Build the owl, but allow us to have the others as well whenever we want to change in the future."

- **The game's own live model, no film:** smooth at any speed, and nothing to download. The owl's is emerald green. The brown of its film can't be had: the scene's light, fog
  and particles do nothing to this model, only taking its colour out does (all tried in the game, 28 Dec). So it is a snowy owl ("you can keep" it), with a hint of teal: an eighth of its
  colour left in (picked of seven shades from white to emerald, "Go with 2"). Nothing changes the green ribbons behind its wings. Drawing it ourselves, as a sheet of pictures in any colour, was turned down. Gold was asked for too: a gold veil over it is a coloured blob on snow, and a gold light turns the teal yellow and lies on the grass round it.
- **The words say what each thing means,** "so it's like they can understand like a dummy": the name it has in the settings, and one plain sentence under it. Never a name alone. No jokes in the news itself: those are in the
  creature's hello and goodbye. A quest from another zone *moves* to the zone you're in: never "too" or "also shows".
- **The words fade in, a piece at a time** (28 Dec, in place of letter by letter): the hello, each piece of news whole, then the buttons, each from when the one before is halfway. All of it in a little over a second.
- **Three pieces of news at once** ("very succinct"), not zone maps alone.
- **Each piece of news is a link** ("they can like hover over and click on one of those rows ... take them directly to the area of the thing in question"): an arrow after its name, and the whole band lit under the mouse. It opens
  the settings right there, with the card it is on in the gold light of a New card for nine seconds ("The relevant settings should be highlighted").
- **It stays while they are followed** ("only disappear if they've clicked on like not now or okay, got it, or show me"): Not now reads Got it from then on. The settings open clear of it and its words where the screen has room.
- **Show me opens General with a card for each,** whatever was told before; opened in any other way the window still has one at a time (`settings.md`).
- **It waits for a calm moment:** out of a fight, not in a dungeon, the settings closed, the tracker locked and on screen. A fight sends it away, and it comes again unless it had said it all. Nobody at it for a minute: it
  goes, for good. New players aren't told. It comes the same way for everybody: Animation speed
  is for the tracker itself, and changes nothing here ("This is a standalone thing").
- **It stands** on the tracker's edge. Its words go beside the tracker where there is no room over it, or the minimap.
- **Where there is no edge (Original) it stands on the first zone's name,** at the end of it beside its words, which always go down the side there, as they mostly do with a frame (28 Dec: "Why don't we do that for the original?").
  It was on the word "Quests", with the words over the tracker; that word is only for a list that is folded away or empty now. On a tracker at the left of the screen it is on the line under the first zone's name, at the right.
  It stays put while the list is scrolled or gets a new order. Turned down: the gold line under "Quests" drawn out for it, and the owl left on the word, far from its own words.

## The next update's news
`V.NEWS` in `UI/Messenger.lua`: the next `number`, `who`, and what is new. A card for each: `news` in `UI/OptionsPages.lua` and `NEWS` in `UI/OptionsChanges.lua`. `/cqt messenger` has it come at once, to look at it.

## The other four
Each is an entry in `V.CAST` (`UI/MessengerCast.lua`) with a `Come` and a `Go`; their films, with every movement and time, are in the user's design library (`2026-12-28-messenger`, the scripts by their names).
The game gives a creature without colours of its own by a display number (`SetModelByCreatureDisplayID`), which `V.SetStage` has to learn with the first of them. What stands beside one (the egg, the letter, the bomb) is an actor more.

| Who | Hello | Goodbye | Display | Model | What it does | Needs |
|---|---|---|---|---|---|---|
| Owl | Hoo there! I bring news. | | | 4225490 | flies in, lands, flies off | built |
| Kobold | You no take setting! ...Okay, you take. | You no take candle. | 139 | 124691 | peeks over the edge, ducks, pops up | the stage cut off at the edge; an edge |
| Chicken | Bawk! Look what I made! | | 304 | 123200 | struts along the edge, lays an egg that rolls after it | the egg, 201375; an edge |
| Gryphon | A letter for you, adventurer! | | 1149 | 124290 | drops a letter in passing, and fetches it | the letter, picture 1331239 |
| Goblin | New! Improved! Barely explodes! | No refunds. | 1140 | 124224 | tumbles in; its bomb blows it away | the bomb, 234505; an edge |

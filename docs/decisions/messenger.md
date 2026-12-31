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
- **It waits for a calm moment:** out of a fight, not in a dungeon, the settings closed, the tracker locked and on screen. It comes the same way for everybody: Animation speed
  is for the tracker itself, and changes nothing here ("This is a standalone thing"). Who gets it, and when it is over: the next section.
- **Where it stands** was the tracker's edge, and on Original the first zone's name: replaced on 30 Dec, below.

## On its own box, the same in every look (30 Dec 2026)
Asked, of the owl on the letters of a zone's name in Original: "looks like it's wrong. Is it possible to have it perched somewhere a bit more... cleanly?", and for a review of its box: "the spacing of the entire container,
the text sizes, the colors, the buttons, the title". Shown as pictures; picked: **A, on its own box, with 1, Tidied**, then seen on all five looks: "Let's make this nice and uniform, consistent across them all." The pictures are in the user's design library
(`2026-12-30-owl-perch`).

- **One place for every look:** its box beside the tracker, its line level with the topmost edge there is to see, on the side that has the screen's middle; the creature on the box's end by the tracker. The other way round at the left of the screen.
  It covers nothing of the tracker, and there is always a straight edge under it. The box comes just before its claws do, and stays until it lifts off.
- **The box:** the same space (18) to letters and buttons on all four sides; the hello 14.5, names 12, what they mean 11 in a lighter grey; a nearly solid ground, as names in the world read through it;
  two buttons as wide as each other, across all of it. It keeps the game's own speech bubble in every look: it is the creature that speaks, not the tracker.
- **That edge** is the border, or in Original the line under "Quests" (where the title has a ground of its own, that). It was the frame's top for an hour, where Original has nothing: "It's a bit high."
- **Whose news it is:** "a user might have something else in their UI and not know what this is relating to". The add-on's own icon, as in the game's list of add-ons, beside the hello, and "From Clean Quest Tracker" under that.
  Turned down: the name without the icon, and the name as the title with the hello under it. The speech bubble's tail towards the tracker looked stuck on, and wasn't shown.
- **Turned down:** on the thin line under "Quests"; lines between the news with the arrows at the edge; a gray Not now. Before that: the gold line under "Quests" drawn out for it, the word "Quests", the letters of a zone's name, the edge of a look's frame.

## Until it has been seen, then never again (30 Dec 2026)
Asked: why it hadn't come to people who updated, or who had the newest version already. In 2.4.0 its news was over for good as soon as its words were there: a fight, a dungeon or a hidden tracker
1.5 seconds later was enough, and so was a minute with nobody at the game. After a fight it wanted 30 quiet seconds, new players were left out, and 2.5.0 had no news of its own.

The rule: "They always should appear for anyone who has not seen it before ... And then once they have seen it, then that's it gone ... The only reason it would come back is if I add in a new feature that I
actually want to actively advertise".
- **For anyone who hasn't seen it,** new players too.
- **Seen** is: something on it was clicked, or its words stood there for a minute with the player at the game (the mouse moved, or they did, in the last ten seconds;
  a flight path flies by itself). Reading with the mouse on it counts too, and it never goes from under that. While they are away it stays and waits.
- **Cut short** by a fight, a dungeon, a hidden or an unlocked tracker, it comes again after eight calm seconds, as often as it takes.
- **The same three pieces of news go out once more, as number 2** (31 Dec 2026): who was wrongly marked in 2.4.0 or 2.5.0 can't be told from who did see it. "It should be just the 3 that happened before ... it goes out, everyone sees it once,
  and then they only see it again if I choose to show new news." New words for the calmer settings and the party hover were offered and turned down.
- **The author is asked before every release** whether it has something to tell (`docs/RELEASING.md`). Nothing gets a new `number` without a yes.

## The next update's news
Only with the author's yes, above.
`V.NEWS` in `UI/Messenger.lua`: the next `number`, `who`, and what is new. A card for each: `news` in `UI/OptionsPages.lua` and `NEWS` in `UI/OptionsChanges.lua`. `/cqt messenger` has it come at once, to look at it.

## The other four
Each is an entry in `V.CAST` (`UI/MessengerCast.lua`) with a `Come` and a `Go`; their films, with every movement and time, are in the user's design library (`2026-12-28-messenger`, the scripts by their names).
The game gives a creature without colours of its own by a display number (`SetModelByCreatureDisplayID`), which `V.SetStage` has to learn with the first of them. What stands beside one (the egg, the letter, the bomb) is an actor more.
"An edge" is their box's (30 Dec): it has to be there before they come.

| Who | Hello | Goodbye | Display | Model | What it does | Needs |
|---|---|---|---|---|---|---|
| Owl | Hoo there! I bring news. | | | 4225490 | flies in, lands, flies off | built |
| Kobold | You no take setting! ...Okay, you take. | You no take candle. | 139 | 124691 | peeks over the edge, ducks, pops up | the stage cut off at the edge; an edge |
| Chicken | Bawk! Look what I made! | | 304 | 123200 | struts along the edge, lays an egg that rolls after it | the egg, 201375; an edge |
| Gryphon | A letter for you, adventurer! | | 1149 | 124290 | drops a letter in passing, and fetches it | the letter, picture 1331239 |
| Goblin | New! Improved! Barely explodes! | No refunds. | 1140 | 124224 | tumbles in; its bomb blows it away | the bomb, 234505; an edge |

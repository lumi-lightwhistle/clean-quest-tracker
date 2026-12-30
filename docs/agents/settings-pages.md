# The settings window: what each field means

For `UI/OptionsPages.lua`, which has every setting (`O.SETTINGS`) and the pages they are on (`O.PAGES`).

O.SETTINGS has each by its id, which is also the saved setting unless it says otherwise:

```text
  kind      "slider", "switch", "steps" (a few words, one at a time), "pictures", "colour", "stone" (the colours of a title) or "button"
  name      what it is called: the usual term for it, one to four words ("Opacity", "Corner radius"), never a sentence. `long`: in Undo and
            in what is found, where the name says too little away from its page
  line      what stands under the name, always: what it does, in one plain line of WIDTH (OptionsRows.lua). Can be a function
  short     the same in a few words, for a switch or a colour that shares its line with another
  more      what is said over the tracker while the mouse is on it, for the few that need more. Can be a function; `live`: as it changes
            under the hand
  keys      the saved settings it is made of, when that isn't its id alone; get() is what is chosen now, and values(choice) the saved
            settings for a choice. A few are two saved settings that are one choice to the player
  key       a function, for one that is kept in two places: which of them counts now
  options   of steps and pictures: { choice, name } each, or a function that returns them (they can go by the module)
  min max step format   of a slider; min can be a function. `switch`: the saved setting that turns it on and off, at the slider itself
  picture   which pictures (OptionsPictures.lua); `columns` how many in a row, `tall` how tall, `bare`: they have an edge of their own
  shown     a function: whether it has a line at all. `theme`: only in a module that is a theme
  needs     what has to be on first. The id of a switch, or a function that returns the words to say
  blocks    of pictures: blocks(choice) says why one of them can't be taken now, what its link says and the setting that leads to (nil: the maps go on, and it is taken); nil when it can
  follow    of a slider: what it changes goes with the hand, between two steps too
  hl        what is shaded on the real tracker while the mouse is on it (TrackerHighlight.lua)
  show      what the tracker in the window shows meanwhile: `buttons` of its title bar, a quest under the mouse (`hover`), its scroll bar (`scroll`)
  words     what else people may call it, for the search
  leads     the search has it before others that fit as well
```

O.PAGES are the pages, in the order of the list. `group`: "module", for what each module keeps for itself, or "tracker", for what is the same
in all of them; `column`: which of the list's two. A page's rows are ids, or { block = "Words" }, a heading.

A module's page is about one part of the tracker, and has all that the module keeps for itself about it. So some settings are on two pages:
Colours and Sizes & spacing (`overview`: what they have, "colour" or "size") have those of all the parts once more. What is the same in every module is only on the pages of the
tracker. `pinned`: these stay in view at the foot, however far the page is rolled.

The pages and their order are the same in every module; only Original has no Border, so there the two under it stand one place higher, and of
Background only the zone maps. The first column has the parts of the tracker, from its top down, and the second what is about all of it. `called`: a shorter name for a setting on that page, under a heading that says the rest. What is on a page
stands in cards (`rows`):

```text
  "id"            a setting with a line to itself, or a block of pictures
  { "id", "id" }  two side by side: switches, sliders and colours. Only the second can be missing in a module; { "id" } is one alone in the left half
  CARD            the next card starts here; { block = words } the same with a heading
  { side = words, line = words, "id", "id" }  two sliders at the right of what they are about; with side = true they go on with the one above
  { maps = words, line = words, "id", "id" }  two sliders with a switch, a picture over each, and a name over both
  { off = id, name = words, line = words }  while that switch is off: says so once at the top of the page, with a button that goes there. Those of
                  the page that wait for it keep their own lines (O.SaidWhy)
  { news = words, line = words, part = key }  what is new, until it was seen: it leads to that one of O.PARTS, or to that setting (O.IsNews)
```

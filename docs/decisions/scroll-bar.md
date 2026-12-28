# Decisions: the scroll bar

## Four styles, in every module (27 Dec 2026)
Asked for: "different like scroll bar design ideas ... as a new option for the user to choose in these settings for all themes ... it shouldn't really get wider, and if it does get wider, it should only get
wider by a couple of pixels". Eleven shown as pictures; picked "4, 6, and 10": Groove, Filled tube and Wisp. Then: "I would like to replace the default one that we have at the moment ... with the polished look".

- **Scroll bar style** on the page Bars (Progress bars until then), with small trackers whose bar moves under the mouse. Each module keeps its own. The bar takes no more room than before: 5 units at the widest.
- **Polished is the default everywhere:** a slim round handle, shaded, on a line that fades out at both ends. **The plain handle it replaces is gone,** not a choice. Someone who never chose a style gets Polished.
- **Groove:** the same handle in a dark channel with a lit edge.
- **Filled tube:** filled as far as the list goes, in the colours of the progress bars. As it moves there is an afterglow, which "kind of gradients to fade out towards the further it is away from the actual core tip": all of it at
  the tip and nothing at its far end, going up as well as down.
- **Wisp:** a light where the list is. "The faster you've done it, like the longer the trail behind it is, and then the trail kind of catches up to you, but like kind of snappy." It swells for a moment as a long trail lands.
- **What marks the place is always exactly there; only light comes after it,** and is gone well inside half a second. At rest nothing runs. With Animation speed Off there is no trail. None either when the list only got longer or shorter.
- The handle of Polished and Groove is as long as the share of the list that shows, and lights up under the mouse and more while held.
- **The preview shows the bar only while the mouse is on the setting,** as if the list were twice as long; its lines end sooner meanwhile, or the bar would lie over the counts.
Shown and not picked: Tapered, Blizzard's own slim one, Rail and slider, Quest mark, List in small, Zone stops, Theme piece; of the trails, a comet without the flash and little lights; the tube without its afterglow.

Room for it in the Lua was made by packing the names in `Core/ZoneNames.lua` (one text for each place) and moving what the fields of a setting mean to `docs/agents/settings-pages.md`.

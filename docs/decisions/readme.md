# Decisions: the README and the CurseForge page

## The picture page (21 Dec 2026)
Playground: https://claude.ai/artifact/Cj9f5ve2pjSKyLW2Zup2gx. It holds the source of every film and the two scripts that
turn them into files. Asked for: a complete redo, built from pictures like Clean Quest Log's page, opening with a film that
starts simple and steps through the features on a made-up list of three zones.
- Order: title, opening film, untracked quests, sorting, search, your own look, then text: works with, install, found a
  problem. Left out by choice: before and after, zones, progress bars and party as pictures of their own, the settings
  window, badges, the commands table.
- Opening film (17 s, picked 24 Dec 2026): simple list, progress bars, who in your party is on the quest, travel. The
  first one had seven steps in 30 s, which the user found too long; the party, promised in the first line, was in no film.
  Its tracking steps and its sorting steps became films of their own, and the zones film went: its travel step is in the
  opening, and it repeated "untrack a zone". Turned down: the same steps moved under Zones, with sorting left in the opening.
- The words sit beside the list, over the game world.
- Search: the whole Quests bar becomes one dark band and the blue is painted into its bronze line, as in the game.
- Your own look starts with the plain background and border; the flourishes are the last step. Each step shows the
  setting's real name, page and value. (`looks` shows the pages and names from before 22 Dec 2026, see settings.md, and ends on
  the corner flourishes, which went on 24 Dec. One made that day, ending on a click that turns the list to Moonglow, was never put
  on the page: Moonglow went the same day. It is in git, 5df3328.)
- **To render again for the release that brings the modules:** `looks`, and `sorting`, which shows the names and the page of
  its two settings from before 26 Dec. The others show no settings page.
- The party box has its real lines, as `Tracker/Party.lua` writes them.
- Rows that swap places fade out and back in on the way, so names never lie on top of each other, and a film ends on
  exactly its first frame: check both frame by frame.
- Quests in the films are real: levels and goals checked on 21 Dec 2026 for a level 15 character. The Coastal Menace
  replaced The Coast Isn't Clear, which has four goals.

## Files
- `docs/readme/*.webp`: 1536 wide, 25 frames a second, transparent corners. To change one, save the playground's
  files in a folder called `site`, and its `scripts/render.mjs.txt` and `scripts/webp.py.txt` beside that folder without
  the `.txt`. Edit, then `node render.mjs <film> <frames folder> quick` (`quick` is this running order; the films are `hero`,
  `untracked`, `sort`, `search`, `looks`) and `python webp.py <frames folder> <film>.webp 72` (`search` has no number at
  the end). The film called `sort` is `sorting.webp`.
- `zones.webp` is no longer on the page. CurseForge's page still loads it until the new text is pasted there: delete it after.
- `docs/curseforge-description.html`: the same page to paste into CurseForge's editor as source. Its pictures load from
  `main`, so merge first, then paste. Change it together with `README.md`.
- The films play in a CurseForge description, loaded straight from GitHub (seen 21 Dec 2026). The old screenshots were
  removed the same day, once nothing used them.

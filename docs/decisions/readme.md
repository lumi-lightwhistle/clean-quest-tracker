# Decisions: the README and the CurseForge page

## The picture page (21 Dec 2026)
Playground: https://claude.ai/artifact/Cj9f5ve2pjSKyLW2Zup2gx. It holds the source of every film and the two scripts that
turn them into files. Asked for: a complete redo, built from pictures like Clean Quest Log's page, opening with a film that
starts simple and steps through the features on a made-up list of three zones.
- Order: title, opening film, zones, search, your own look, then text: works with, install, found a
  problem. Left out by choice: before and after, progress bars, sorting and party as pictures of their own, the settings
  window, badges, the commands table.
- Untracked quests had a section of their own at first; the user took it out once the page was up. The opening film still
  shows them.
- Opening film (30 s): simple list, untrack a zone, show untracked, track a zone, progress bars, sort by difficulty,
  finished quests to the top or bottom. The words sit beside the list, over the game world.
- Search: the whole Quests bar becomes one dark band and the blue is painted into its bronze line, as in the game.
- Your own look starts with the plain background and border; the flourishes are the last step. Each step shows the
  setting's real name, page and value. (`looks` and `hero` show the pages and names from before 22 Dec 2026, see
  settings.md, and `looks` ends on the corner flourishes, which went on 24 Dec: render both again for the release that
  brings the Theme page.)
- Quests in the films are real: levels and goals checked on 21 Dec 2026 for a level 15 character. The Coastal Menace
  replaced The Coast Isn't Clear, which has four goals.

## Files
- `docs/readme/*.webp`: 1536 wide, 25 frames a second, transparent corners. To change one, save the playground's
  files in a folder called `site`, and its `scripts/render.mjs.txt` and `scripts/webp.py.txt` beside that folder without
  the `.txt`. Edit, then `node render.mjs <film> <frames folder>` and `python webp.py <frames folder> <film>.webp`
  (add `72` at the end for `hero` and `looks`: a third smaller, the text as sharp).
- `docs/curseforge-description.html`: the same page to paste into CurseForge's editor as source. Its pictures load from
  `main`, so merge first, then paste. Change it together with `README.md`.
- The films play in a CurseForge description, loaded straight from GitHub (seen 21 Dec 2026). The old screenshots were
  removed the same day, once nothing used them.

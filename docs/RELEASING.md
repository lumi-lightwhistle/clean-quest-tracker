# Releasing

How a change reaches players. The same way of working as Clean Quest Log.

## The flow
1. **Pull request.** The title is the changelog line players read (`changelog` skill): `feat:` goes under New, `fix:`
   under Fixed, `perf:` under Faster. `refactor`, `docs`, `chore`, `ci` and `test` stay out. More for players in the
   same pull request: list it in the description, `- feat: ...`.
2. **Checks.** `lua-syntax` runs `python tools/prereview.py --ci`: everything that can be checked without the game.
   `conventional-title` checks the title. `zip` builds the zip players would get and checks it. Its page shows the
   changelog if you released next, and has the add-on to download: extract it into
   `Interface\AddOns\CleanQuestTracker` to try the pull request in game.
3. **Merge.** Squash only. Merging publishes nothing, so several pull requests can go out in one release.
4. **Ask about the messenger, every time.** Before a release, name what is new in it and ask the user in so many words whether the
   messenger (the owl) should tell players of any of it. Never decide that for them, either way. With a yes, its news gets the
   next number (`docs/decisions/messenger.md`, The next update's news) in a pull request before the release; without one nothing
   changes, and it only comes to those who haven't seen the last news.
5. **Release.** GitHub > Actions > Release > Run workflow, or:

   ```powershell
   gh workflow run release.yml
   ```

   It repeats the checks, works out the version and changelog, builds and checks the zip, uploads it to CurseForge, then
   makes the tag and the GitHub release. Options: `-f dry_run=true` builds and checks but publishes nothing,
   `-f kind=beta` makes a beta, `-f version=1.0.0` sets the number.

## Versions and the changelog
- `python tools/release.py` shows the next release from here (`git fetch --tags` first). From 1.0 a `feat` raises the
  middle number, anything else the last, and a title with `!` (`feat!: ...`) the first; or give the version by hand.
  Going from 0.x to 1.0.0 is always by hand: below 1.0 each release raises the last number, and a `!` the middle one.
  With nothing for players since the last release, it stops and says so.
- The version lives in the tag. The `.toc` here says `dev`, so a copy from the repository shows "dev" in the settings
  window, and a player's zip shows its number.
- `CHANGELOG.md` holds the versions up to 0.10.4 and no longer changes. The tool writes the full history into each zip,
  with a line between versions, and CurseForge shows it. The GitHub release shows that version's own lines.

## Game versions
- **Nothing by hand.** Each release looks up what is live and what is on the test realm (`tools/game_versions.py`) and writes it
  in the zip's `## Interface`. The packager makes CurseForge's Supported Game Versions from that. The live version is always
  in it. The line in the repository is what is used when the lookup gets no answer (the run then shows a warning).
- **After a game patch.** A hotfix (the same 1.60.x) needs nothing. Nor does a new 1.60.x that was on the test realm when the
  last release went out: it is in that release already. Otherwise release once more; with nothing new for players, give
  the version by hand.

## When something fails
Look at the run's page first: which step is red?
- **Before "Upload to CurseForge":** nothing was published. Fix it and run the workflow again.
- **"Upload to CurseForge" itself:** look at the add-on's files on CurseForge. If the new one isn't there, run it again.
  If it is there more than once (the packager retries by itself), delete the extra. If it is there, make the GitHub
  release by hand, as below.
- **The second job, `github`:** the file is on CurseForge already. Choose "Re-run failed jobs", which repeats only this
  job. Never "Re-run all jobs": that uploads again.

By hand, with the run's number from its address and the commit it ran on (add `--prerelease` for a beta):

```powershell
gh run download RUN -n release-X.Y.Z -D out
```

```powershell
gh release create vX.Y.Z out/CleanQuestTracker-X.Y.Z.zip out/release.json --target COMMIT --title vX.Y.Z --notes-file out/notes.md
```

## What GitHub needs
- `main` takes changes only through a pull request with `lua-syntax` and `conventional-title` passing. No approval is
  needed, and only the owner can merge. The owner's own direct pushes aren't blocked, so the rule there is a habit.
  `zip` should be required too, once a pull request with it has merged.
- Squash merging only, with "Pull request title and description" as the message: the changelog is read from it. Merged
  branches are deleted.
- The secret `CF_API_KEY` (a CurseForge API token) and `## X-Curse-Project-ID` in the `.toc`.
- Dependabot opens one pull request a month for the actions the workflows use. Merge it when its checks pass.

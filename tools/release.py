"""The next release's version and changelog, worked out from the pull requests merged into main since the last release
(docs/RELEASING.md). The Release workflow runs it; CI's zip job runs it as a preview. It writes only the files that
--changelog and --github-output name.

Usage: python tools/release.py                      preview the next release here
       python tools/release.py [--kind release|beta] [--version X.Y.Z] [--pr-title TITLE] [--pr-body TEXT]
                               [--changelog FILE] [--github-output FILE]
       python tools/release.py --self-test          check the rules below on a made-up repository

- The last release is the newest vX.Y.Z tag in HEAD's history. Pull requests are squash-merged, so each commit after it
  is one pull request: its title, with the pull request's description as the body.
- `feat` titles go under New, `fix` under Fixed, `perf` under Faster. Other types (refactor, docs, chore, ci, test) are
  not for players and stay out. "fix: party count wrong (#12)" becomes "Party count wrong ([#12](link))".
- A pull request with more for players lists the rest in its description: `- feat: ...`. GitHub wraps descriptions at 72
  characters when it merges, so an entry runs on until an empty line, a new list item or a heading.
- The version: below 1.0 every release raises the last number, and a breaking title (`feat!:`, or any type with `!`) the
  middle one. From 1.0: breaking raises the first, feat the middle, the rest the last. --version sets it by hand. A beta
  adds `-beta.N`. After a beta with a higher number, that number is next.
- It refuses, with exit code 1: a number that isn't above the last release, code older than a release or beta that is
  already out (an old run started again), and a second beta of the same code.
- Nothing for players since the last release: exit code 3, unless --version is given.
- --pr-title and --pr-body add a pull request that isn't merged yet (CI's "if you release after this").
- --changelog writes the whole history, newest first: this version, every release tagged since CHANGELOG.md was frozen
  (betas left out), then CHANGELOG.md's own versions, with a line across the page between one version and the next. It
  goes in the zip, and CurseForge shows it.
"""
import argparse
import datetime
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = "https://github.com/lumi-lightwhistle/clean-quest-tracker"
SECTIONS = [("feat", "✨ New"), ("fix", "🐛 Fixed"), ("perf", "⚡ Faster")]
TITLE = re.compile(r"^(?P<type>[a-z]+)(?:\([^)]*\))?(?P<breaking>!)?:\s*(?P<text>.+?)\s*$")
NUMBER = re.compile(r"\s*\(#(\d+)\)$")
TAG = re.compile(r"^v(\d+)\.(\d+)\.(\d+)(?:-beta\.(\d+))?$")
WRAPPED = re.compile(r"\r?\n[ \t]*(?![-*+] |#+ |\s|$)")  # a line break inside a paragraph or list entry, indented or not
NOTHING = 3
HEADING = re.compile(r"^## \[?(\d+\.\d+\.\d+)\b", re.M)
DIVIDER = "\n\n---\n\n"  # a line across the page; right under text, without the empty line, it would mean a heading


def git(*args, cwd):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, encoding="utf-8", check=True).stdout


def tags(cwd, *which):
    """[(name, (x, y, z), beta number or None)] for the release tags, newest first. `which`: more for `git tag`."""
    found = []
    for name in git("tag", *which, "--list", "v*", cwd=cwd).split():
        match = TAG.match(name)
        if match:
            x, y, z, beta = match.groups()
            found.append((name, (int(x), int(y), int(z)), int(beta) if beta else None))
    return sorted(found, key=lambda t: (t[1], t[2] is None, t[2] or 0), reverse=True)


def merged(since, until, cwd):
    """[(title, body)] of the commits after `since` up to `until`, oldest first."""
    span = f"{since}..{until}" if since else until
    out = git("log", "--reverse", "--first-parent", "--format=%s%x1f%b%x1e", span, cwd=cwd)
    commits = [entry.strip("\n") for entry in out.split("\x1e")]
    return [tuple(entry.split("\x1f", 1)) for entry in commits if entry]


def notes(commits):
    """({section heading: [lines]}, whether any change is breaking) for [(title, body)]."""
    lines, breaking = {}, False
    for title, body in commits:
        number = NUMBER.search(title.strip())
        link = f" ([#{number.group(1)}]({REPO}/pull/{number.group(1)}))" if number else ""
        extra = re.findall(r"^- ((?:feat|fix|perf)\b[^\r\n]*)", WRAPPED.sub(" ", body or ""), re.M)
        for entry in [NUMBER.sub("", title.strip())] + extra:
            match = TITLE.match(entry)
            if not match:
                continue
            breaking = breaking or bool(match.group("breaking"))
            heading, text = dict(SECTIONS).get(match.group("type")), match.group("text")
            if heading:
                lines.setdefault(heading, []).append(text[:1].upper() + text[1:] + link)
    return lines, breaking


def render(version, date, lines):
    out = [f"## {version} ({date})", ""]
    for _, heading in SECTIONS:
        if lines.get(heading):
            out += [f"### {heading}", ""] + [f"* {line}" for line in lines[heading]] + [""]
    return "\n".join(out)


def bump(last, lines, breaking):
    x, y, z = last
    if x == 0:
        return (0, y + 1, 0) if breaking else (0, y, z + 1)
    if breaking:
        return (x + 1, 0, 0)
    return (x, y + 1, 0) if lines.get(SECTIONS[0][1]) else (x, y, z + 1)


def frozen(cwd):
    """CHANGELOG.md from its first version heading on: the versions written before this tool. As committed, since the file
    on disk may be this tool's own output."""
    there = git("ls-tree", "--name-only", "HEAD", "CHANGELOG.md", cwd=cwd).strip()
    text = git("show", "HEAD:CHANGELOG.md", cwd=cwd) if there else ""
    first = HEADING.search(text)
    return text[first.start():].strip() if first else ""


def divided(changelog):
    """The changelog with a line across the page between one version and the next."""
    starts = [match.start() for match in HEADING.finditer(changelog)]
    versions = [changelog[start:end].strip() for start, end in zip(starts, starts[1:] + [None])]
    return changelog[:starts[0]] + DIVIDER.join(versions) + "\n"


class Nothing(Exception):
    """There is nothing for players to release."""


def plan(cwd=ROOT, kind="release", version=None, pr_title=None, pr_body=None, today=None):
    """{version, tag, notes, changelog}; Nothing or SystemExit with the reason when there is no release to make."""
    today = today or datetime.datetime.now(datetime.timezone.utc).date().isoformat()
    every = tags(cwd, "--merged", "HEAD")
    releases = [t for t in every if t[2] is None]
    if not releases:
        raise SystemExit("No vX.Y.Z tag in this history: fetch the tags first (git fetch --tags).")
    last_tag, last = releases[0][0], releases[0][1]
    commits = merged(last_tag, "HEAD", cwd)
    if pr_title:
        commits.append((pr_title, pr_body or ""))
    lines, breaking = notes(commits)
    if version and not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise SystemExit(f"The version must look like 1.2.3, not {version!r}.")
    if not lines and not version:
        raise Nothing(f"Nothing for players since {last_tag}: no feat, fix or perf pull requests.")
    newer = [t[0] for t in tags(cwd) if t not in every and t[1] > last]
    if newer and not pr_title:  # a preview may be of an old branch
        raise SystemExit(f"{newer[0]} was made from newer code than this. Start from main as it is now.")
    number = tuple(int(n) for n in version.split(".")) if version else max(bump(last, lines, breaking), every[0][1])
    if number <= last:
        raise SystemExit(f"{'%d.%d.%d' % number} is not newer than the last release, {last_tag}.")
    new = "%d.%d.%d" % number
    if kind == "beta":
        used = [t for t in every if t[2] is not None and t[1] == number]
        if used and not git("rev-list", f"{used[0][0]}..HEAD", cwd=cwd).strip():
            raise SystemExit(f"{used[0][0]} is this same code: nothing has been merged since.")
        new = f"{new}-beta.{used[0][2] + 1 if used else 1}"
    section = render(new, today, lines)
    history = frozen(cwd)
    written = set(HEADING.findall(history))
    parts = ["# Changelog", "", section]
    for index, (name, _, _) in enumerate(releases):
        if name[1:] in written:
            continue
        before = releases[index + 1][0] if index + 1 < len(releases) else None
        date = git("log", "-1", "--format=%cs", name, cwd=cwd).strip()
        parts.append(render(name[1:], date, notes(merged(before, name, cwd))[0]))
    if history:
        parts.append(history)
    return {"version": new, "tag": "v" + new, "notes": section, "changelog": divided("\n".join(parts))}


def self_test():
    """Every rule in the docstring, on a repository made in a temporary folder."""
    problems = []

    def check(what, got, want=True):
        if got != want:
            problems.append(f"{what}: got {got!r}, want {want!r}")

    def refused(what, reason=SystemExit, **options):
        try:
            plan(folder, **options)
            problems.append(f"{what}: want a refusal")
        except reason:
            pass

    # Inside a git hook or `git rebase --exec` these name the real repository: drop them, or this would write to it.
    for name in [n for n in os.environ if n.startswith("GIT_")]:
        del os.environ[name]
    os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1", GIT_AUTHOR_DATE="2026-12-20T10:00:00Z",
                      GIT_COMMITTER_DATE="2026-12-20T10:00:00Z")
    new, fixed, faster = (heading for _, heading in SECTIONS)
    with tempfile.TemporaryDirectory() as folder:
        def run(*args):
            subprocess.run(["git", *args], cwd=folder, check=True, capture_output=True)

        def commit(title, body=""):
            run("commit", "-q", "--allow-empty", "-m", title, "-m", body)

        run("init", "-q")
        run("config", "user.email", "test@example.com")
        run("config", "user.name", "test")
        Path(folder, "CHANGELOG.md").write_text(
            "# Changelog\n\nNewer versions are on the Releases page.\n\n## [0.1.0](link) (2026-12-09)\n\n* First.\n",
            encoding="utf-8")
        run("add", "-A")
        commit("feat: Start")
        refused("no tag yet")
        run("tag", "v0.1.0")
        commit("docs: Notes (#2)")
        refused("only docs since the tag", Nothing)
        check("by hand with nothing for players", plan(folder, version="0.2.0")["version"], "0.2.0")
        refused("a version already released", version="0.1.0")
        refused("a malformed version", version="v2")
        commit("fix(party): count wrong (#3)")
        commit("feat: Zones (#4)", "Why.\r\n\r\n- fix: a row's hover\r\n* fix: not a listed line\r\n- docs: not for players")
        commit("perf: Idle work")
        got = plan(folder)
        wrapped = "Why it\r\nwas so.\r\n\r\n- feat: Sort by difficulty (Quests page,\r\nSorting)\r\n- fix: One\r\n## More"
        check("a wrapped line is read whole", notes([("docs: A", wrapped)])[0],
              {new: ["Sort by difficulty (Quests page, Sorting)"], fixed: ["One"]})
        check("an indented line too, but not a list in the entry", notes([("docs: A", "- feat: One\n  (two)\n  - three")])[0],
              {new: ["One (two)"]})
        check("below 1.0 the last number goes up", got["version"], "0.1.1")
        check("sections in order", re.findall(r"^### (.+)$", got["notes"], re.M), [new, fixed, faster])
        check("a capital, and the link", f"* Count wrong ([#3]({REPO}/pull/3))\n" in got["notes"])
        check("a line from the description", f"* A row's hover ([#4]({REPO}/pull/4))\n" in got["notes"])
        check("other lines stay out", "not a listed" in got["notes"] or "not for players" in got["notes"], False)
        check("a title without a number", "* Idle work\n" in got["notes"])
        check("frozen history kept", got["changelog"].rstrip().endswith("* First."))
        check("the frozen file's own note left out", "Newer versions" in got["changelog"], False)
        check("a frozen version isn't written twice", got["changelog"].count("0.1.0"), 1)
        check("beta", plan(folder, kind="beta")["version"], "0.1.1-beta.1")
        run("tag", "v0.1.1-beta.1")
        refused("a second beta of the same code", kind="beta")
        commit("docs: More notes")
        check("second beta", plan(folder, kind="beta")["version"], "0.1.1-beta.2")
        check("a release after a beta", plan(folder)["version"], "0.1.1")
        check("breaking below 1.0", plan(folder, pr_title="feat!: New saves")["version"], "0.2.0")
        check("breaking of another type", plan(folder, pr_title="refactor!: New saves")["version"], "0.2.0")
        run("tag", "v0.3.0-beta.1")
        check("a release after a beta numbered by hand", plan(folder)["version"], "0.3.0")
        commit("docs: Still more notes")
        check("the next beta after it", plan(folder, kind="beta")["version"], "0.3.0-beta.2")
        run("tag", "-d", "v0.3.0-beta.1")
        run("switch", "-q", "-c", "later")
        commit("feat: Later")
        run("tag", "v0.4.0")
        run("switch", "-q", "-")
        refused("an old run after a newer release")
        refused("an old run with a higher number typed in", version="0.5.0")
        check("a preview of an old branch", plan(folder, pr_title="fix: A")["version"], "0.1.1")
        run("tag", "v0.4.0-beta.1", "v0.4.0")
        run("tag", "-d", "v0.4.0")
        refused("an old run after a newer beta", version="0.5.0")
        run("tag", "-d", "v0.4.0-beta.1")
        run("tag", "v0.1.1")
        got = plan(folder, pr_title="fix: Preview", pr_body="- feat: More")
        check("a pull request on top", [got["version"], "* Preview\n" in got["notes"], "* More\n" in got["notes"]],
              ["0.1.2", True, True])
        check("a tagged release is rebuilt", "## 0.1.1 (2026-12-20)" in got["changelog"])
        check("its lines appear once", got["changelog"].count("* Zones"), 1)
        check("betas left out", "beta" in got["changelog"], False)
        check("a line between versions, none before the first or after the last",
              re.findall(r"^(?:---$|## \[?[\d.]+)", got["changelog"], re.M),
              ["## 0.1.2", "---", "## 0.1.1", "---", "## [0.1.0"])
        check("an empty line on both sides of it", got["changelog"].count("\n\n---\n\n"), 2)
        check("no line in a version's own notes", "---" in got["notes"], False)
        Path(folder, "CHANGELOG.md").write_text(got["changelog"], encoding="utf-8")
        check("the same again over its own output",
              plan(folder, pr_title="fix: Preview", pr_body="- feat: More")["changelog"] == got["changelog"])
        run("tag", "v1.0.0")
        check("fix from 1.0", plan(folder, pr_title="fix: A")["version"], "1.0.1")
        check("feat from 1.0", plan(folder, pr_title="feat: A")["version"], "1.1.0")
        check("breaking from 1.0", plan(folder, pr_title="fix!: A")["version"], "2.0.0")
    for problem in problems:
        print("FAIL " + problem)
    print("release self-test: " + (f"{len(problems)} problem(s)" if problems else "ok"))
    return 1 if problems else 0


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--kind", choices=["release", "beta"], default="release")
    for name in ("--version", "--pr-title", "--pr-body", "--changelog", "--github-output"):
        parser.add_argument(name)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    try:
        got = plan(kind=args.kind, version=args.version, pr_title=args.pr_title, pr_body=args.pr_body)
    except Nothing as reason:
        print(reason)
        return NOTHING
    if args.changelog:
        Path(args.changelog).write_text(got["changelog"], encoding="utf-8", newline="\n")
    if args.github_output:
        with open(args.github_output, "a", encoding="utf-8", newline="\n") as out:
            out.write(f"version={got['version']}\ntag={got['tag']}\n")
    print(got["notes"])
    return 0


if __name__ == "__main__":
    sys.exit(main())

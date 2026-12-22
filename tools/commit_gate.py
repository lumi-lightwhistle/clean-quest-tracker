"""Claude Code hook: stops `git commit` while the checks that need no game are failing.

Wired up in .claude/settings.json as a PreToolUse hook on the Bash and PowerShell tools. Claude Code passes the tool call
as JSON on stdin. Anything that is not a `git commit` passes straight through. For a commit it finds the checkout being
committed in (the call's folder, then any `cd` before the commit, then `git -C`) and runs that checkout's own
tools/prereview.py; if that reports problems, the commit is blocked (exit code 2) and Claude gets the report to fix them.

Rules that keep it from getting in the way:
  - Quoted text and heredoc bodies are ignored, so `gh pr create --body "run git commit"` or `grep "git commit"` is not
    a commit.
  - A crash in prereview.py (as opposed to problems it reports) never blocks; it prints a warning instead. CI still fails.
  - A commit in another repository is not checked. Every worktree of this one is.

Usage: python tools/commit_gate.py --self-test
The other half of a review, the independent reviewers, is the pre-commit-review skill.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# git, then any options before the sub-command (-C <dir>, -c <k=v>, --git-dir <dir>, --no-pager ...), then commit.
COMMIT = re.compile(
    r"(?:^|[;&|(\n]\s*|\s)git(?:\.exe)?"
    r"(?:\s+(?:-[Cc]\s+\S+|--(?:git-dir|work-tree|namespace|exec-path)(?:\s+|=)\S+|--?[\w.-]+(?:=\S*)?))*"
    r"\s+commit(?![\w-])"
)
GO = re.compile(r"(?:^|[;&|(\n])\s*(?:cd|pushd|Set-Location)\s+(?!-)(\S+)")
INSIDE = re.compile(r"\s-C\s+(\S+)")


def masked(command):
    """The command with heredoc bodies and quoted text (which are not commands) blanked out, every position kept."""
    def blank(match):
        return re.sub(r"[^\n]", "_", match.group(0))
    command = re.sub(r"<<-?\s*['\"]?(\w+)['\"]?[^\n]*\n.*?\n\s*\1\b", blank, command, flags=re.S)
    return re.sub(r'"(?:[^"\\]|\\.)*"|\'[^\']*\'', blank, command)


def folders(command, cwd):
    """The folder of each `git commit` in the command."""
    plain, found = masked(command), []
    for commit in COMMIT.finditer(plain):
        folder = Path(cwd)
        steps = [m.span(1) for m in GO.finditer(plain, 0, commit.start() + 1)]
        steps += [m.span(1) for m in INSIDE.finditer(plain, commit.start(), commit.end())]
        for start, end in steps:
            name = re.sub(r"^/([A-Za-z])/", r"\1:/", command[start:end].strip("\"'").rstrip(";"))
            if (folder / name).is_dir():  # else a variable or a typo: stay where we were
                folder = folder / name
        found.append(folder)
    return found


def checkout(folder):
    """(the checkout's top folder, the repository it belongs to), or None outside git."""
    out = subprocess.run(["git", "-C", str(folder), "rev-parse", "--path-format=absolute", "--show-toplevel",
                          "--git-common-dir"], capture_output=True, text=True, encoding="utf-8")
    return tuple(Path(line).resolve() for line in out.stdout.splitlines()) if out.returncode == 0 else None


def self_test():
    here = ROOT.as_posix()
    above = ROOT.parent.as_posix()
    cases = [
        ("git status", []), ('gh pr create --body "run git commit"', []), ("git commit-graph write", []),
        ("cat <<'E'\ngit commit\nE\n", []), ("git commit -m x", [ROOT]), ("git add -A && git commit -m 'a; b'", [ROOT]),
        (f'cd "{above}" && git commit -m x', [ROOT.parent]), (f'cd "{above}"; cd "{here}"; git commit', [ROOT]),
        (f'git -C "{above}" -c a.b=c commit', [ROOT.parent]), ("cd tools\ngit commit", [ROOT / "tools"]),
        ('cd "$W" && git commit', [ROOT]),
        ("git commit -m \"$(cat <<'E'\nA title\nE\n)\"", [ROOT]),
    ]
    failed = 0
    for command, want in cases:
        got = [f.resolve() for f in folders(command, ROOT)]
        if got != want:
            failed += 1
            print(f"FAIL {command!r}: {got}, want {want}")
    print("commit_gate self-test: " + (f"{failed} problem(s)" if failed else "ok"))
    return 1 if failed else 0


def main():
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in sys.argv:
        return self_test()
    try:
        call = json.load(sys.stdin)
    except ValueError:
        return 0
    if not isinstance(call, dict):
        return 0
    command = (call.get("tool_input") or {}).get("command")
    if not isinstance(command, str):
        return 0
    ours, blocked = checkout(ROOT), 0
    found = {checkout(folder) for folder in folders(command, call.get("cwd") or ROOT)} - {None}
    for top, repository in found:
        if not ours or repository != ours[1] or not (top / "tools" / "prereview.py").is_file():
            continue
        result = subprocess.run([sys.executable, "tools/prereview.py"], cwd=top, capture_output=True, text=True,
                                encoding="utf-8", errors="replace")
        if result.returncode == 0:
            continue
        if result.returncode != 1 or not result.stdout.rstrip().endswith("problem(s)"):
            sys.stderr.write(f"Warning: tools/prereview.py crashed in {top}, so the commit was not checked.\n"
                             + result.stderr)
            continue
        sys.stderr.write(f"Commit blocked: the checks found problems in {top}. Fix them, then run the pre-commit-review "
                         "skill before committing.\n\n" + result.stdout)
        blocked = 2
    return blocked


if __name__ == "__main__":
    sys.exit(main())

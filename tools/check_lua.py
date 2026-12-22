"""Checks the Lua with the game's own Lua version, 5.1 (from the `lupa` package: pip install lupa).

Usage: python tools/check_lua.py               every Lua file
       python tools/check_lua.py FILE ...      only these
       python tools/check_lua.py --self-test

1. Every file compiles, so a syntax error shows here with its line and not in the game.
2. The add-on's own files (the .toc's list) use only the global names in tools/globals.txt. A misspelled name, a missing
   `local` or a local used outside its block all turn into a global by accident: silent in Lua, nil in the game. The
   compiled code is read rather than the text, so Lua's own scoping decides what is a global.

A new game function: add its name to tools/globals.txt. One that may not exist in every client: read it with
`rawget(_G, "Name")` or `_G["Name"]`, which this doesn't flag.
Exit code 0 clean, 1 problems, 77 no lupa here (tools/prereview.py reports that as a skip; CI always has it).
"""
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOC = "CleanQuestTracker.toc"
ALLOWED = ROOT / "tools" / "globals.txt"
# The only globals the add-on creates: its table, its saved settings and its slash commands.
CREATES = {"CleanQuestTracker", "CleanQuestTrackerDB"} | {f"SLASH_CLEANQUESTTRACKER{n}" for n in (1, 2, 3, 4)}
NO_LUA = 77
GETGLOBAL, SETGLOBAL = 5, 7  # Lua 5.1 opcodes


class Chunk:
    """Reads the globals out of one compiled Lua 5.1 chunk: `found` is [(name, line, written)]."""

    def __init__(self, data):
        self.data, self.at, self.found = data, 12, []
        self.order = "little" if data[6] else "big"
        self.int_size, self.size_size, self.code_size, self.number_size = data[7:11]
        self.function()

    def take(self, size):
        self.at += size
        return self.data[self.at - size:self.at]

    def number(self, size=None):
        return int.from_bytes(self.take(size or self.int_size), self.order)

    def string(self):
        return self.take(self.number(self.size_size))[:-1].decode("utf-8", "replace")

    def constant(self):
        kind = self.take(1)[0]
        if kind == 4:
            return self.string()
        self.take({0: 0, 1: 1, 3: self.number_size}[kind])  # nil, boolean, number: skipped

    def function(self):
        self.string()  # source name
        self.take(2 * self.int_size + 4)  # its lines, then upvalues, parameters, vararg and stack size
        code = [self.number(self.code_size) for _ in range(self.number())]
        constants = [self.constant() for _ in range(self.number())]
        for _ in range(self.number()):
            self.function()
        lines = [self.number() for _ in range(self.number())]
        for _ in range(self.number()):  # names of locals, each with its two positions
            self.string()
            self.take(2 * self.int_size)
        for _ in range(self.number()):  # names of upvalues
            self.string()
        for word, line in zip(code, lines):
            if word & 0x3F in (GETGLOBAL, SETGLOBAL):
                self.found.append((constants[word >> 14], line, word & 0x3F == SETGLOBAL))


def compiler():
    """source bytes, name -> (compiled bytes, None) or (None, error); None when lupa isn't installed."""
    try:
        from lupa import lua51
    except ImportError:
        return None
    lua = lua51.LuaRuntime(encoding=None, unpack_returned_tuples=True)
    return lua.eval(b"""function(source, name)
        local chunk, err = loadstring(source, name)
        if not chunk then return nil, err end
        return string.dump(chunk), nil
    end""")


def allowed():
    lines = ALLOWED.read_text(encoding="utf-8").splitlines()
    return {line.strip() for line in lines if line.strip() and not line.startswith("#")}


def listed(toc):
    """The Lua and XML files the text of a .toc loads, in order."""
    lines = (line.strip() for line in toc.splitlines())
    return [line.replace("\\", "/") for line in lines if line.endswith((".lua", ".xml")) and not line.startswith("#")]


def toc_files(root=ROOT):
    return listed((root / TOC).read_text(encoding="utf-8-sig"))


def check(names, addon, known, root=ROOT):
    """Problems in the files `names`; those also in `addon` have their globals checked against `known`. None: no lupa."""
    compile_lua = compiler()
    if compile_lua is None:
        return None
    problems = []
    for name in names:
        compiled, error = compile_lua((root / name).read_bytes(), b"@" + name.encode())
        if error:
            problems.append(error.decode("utf-8", "replace"))
        elif name in addon:
            for variable, line, written in Chunk(compiled).found:
                if written and variable not in CREATES:
                    problems.append(f"{name}:{line}: sets the global '{variable}': is a `local` missing?")
                elif not written and variable not in known and variable not in CREATES:
                    problems.append(f"{name}:{line}: '{variable}' is not a known name: a typo, a local out of reach, "
                                    "or a new game function to add to tools/globals.txt")
    return problems


def self_test():
    files = {
        "good.lua": "local a = 1\nlocal function f(x) return x + a end\nprint(f(2), 'é', 1.5, true, nil)\n",
        "syntax.lua": "local function f()\n\tif true then\n\t\treturn 1\nend\n",
        "typo.lua": "local quest = 1\nlocal function f()\n\treturn print(qeust)\nend\nreturn f\n",
        "scope.lua": "do\n\tlocal helper = 1\nend\nreturn function() return helper end\n",
        "leak.lua": "local function f()\n\tcount = 1\nend\nreturn f\n",
        "saved.lua": "CleanQuestTrackerDB = CleanQuestTrackerDB or {}\n",
        "test.lua": "anything = 1\n",
    }
    want = {"syntax.lua": "syntax.lua:5:", "typo.lua": "typo.lua:3: 'qeust'", "scope.lua": "scope.lua:4: 'helper'",
            "leak.lua": "leak.lua:2: sets the global 'count'"}
    failed = 0
    with tempfile.TemporaryDirectory() as folder:
        for name, text in files.items():
            Path(folder, name).write_text(text, encoding="utf-8")
            got = check([name], set(files) - {"test.lua"}, {"print"}, Path(folder))
            if got is None:
                print("check_lua self-test: skipped, no lupa")
                return NO_LUA
            expected = want.get(name)
            if (len(got) != 1 or expected not in got[0]) if expected else got:
                failed += 1
                print(f"FAIL {name}: {got}, want {expected}")
    print("check_lua self-test: " + (f"{failed} problem(s)" if failed else "ok"))
    return 1 if failed else 0


def lua_files(pattern="*.lua"):
    """Every Lua file git knows about (tracked, or new and not ignored): never build output or copies."""
    out = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", pattern], cwd=ROOT, capture_output=True,
                         text=True, encoding="utf-8", check=True).stdout
    return sorted({n for n in out.splitlines() if (ROOT / n).is_file()})


def main(args):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if args == ["--self-test"]:
        return self_test()
    names = lua_files()
    if args:
        asked = {Path(a).resolve() for a in args}
        names = [n for n in names if (ROOT / n).resolve() in asked]
        if len(names) != len(asked):
            print("Not a Lua file of this repository: "
                  + ", ".join(str(a) for a in asked - {(ROOT / n).resolve() for n in names}))
            return 1
    problems = check(names, set(toc_files()), allowed())
    if problems is None:
        print("No Lua 5.1 here: pip install lupa")
        return NO_LUA
    print("\n".join(problems + [f"{len(names)} Lua file(s), {len(problems)} problem(s)"]))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

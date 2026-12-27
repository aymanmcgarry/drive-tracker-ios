#!/usr/bin/env python3
"""Breaks every line of the rules in Core/, one small change at a time, and lists what no test notices.
broken_lines.py has the breaks somebody thought of. This one doesn't choose: it takes out each statement, turns each comparison
around, swaps and/or and true/false, and moves each number a little.
Needs Docker, about 2 seconds a change on four cores:  python3 ci/every_line.py [Core/Recording.swift ...]
What is listed is either a missing test or a change that makes no difference. The second kind is listed in makes_no_difference.txt, with the reason."""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from queue import Queue

def no_difference():
    lines = [line for line in open("ci/makes_no_difference.txt", encoding="utf-8").read().split("\n")[1:] if line and not line.startswith("# ")]
    return {tuple(lines[at : at + 3]) for at in range(0, len(lines), 3)}


SWAPS = [(" >= ", " > "), (" <= ", " < "), (" > ", " >= "), (" < ", " <= "), (" >= ", " < "), (" <= ", " > "), (" > ", " <= "), (" < ", " >= "), (" == ", " != "), (" != ", " == "), (" && ", " || "), (" || ", " && "),
         ("true", "false"), ("false", "true"), (" + ", " - "), (" - ", " + "), ("max(", "min("), ("min(", "max("), ("..<", "..."), (".first", ".last"), (".last", ".first")]
NOT_STATEMENTS = re.compile(r"^(//|import |}|@|case |default|let |var |private |static |func |mutating |struct |enum |init|extension |typealias |#|\.|\"|\]|\)|for |switch |return switch|deinit|nonisolated|final |class )")


def changes(path):
    """Every change to a file: the line's number, the line as it was and as it becomes."""
    in_words = False
    for number, line in enumerate(open(path, encoding="utf-8").read().split("\n")):
        code = line.split(" // ")[0]
        bare = code.strip()
        if bare.count('"""') % 2: in_words = not in_words
        if in_words or not bare or bare.startswith("//"): continue
        # A statement that fits on its line can go. One that opens a block can't.
        if not NOT_STATEMENTS.match(bare) and bare.count("{") == bare.count("}") and bare.count("(") == bare.count(")"): yield number, line, ""
        plain = re.sub(r'"(?:[^"\\]|\\.)*"', lambda words: "\0" * len(words[0]), code)  # words are checked elsewhere
        for old, new in SWAPS:
            for found in re.finditer(re.escape(old), plain):
                if old[0].isalpha() and plain[found.start() - 1 : found.start()].isalnum(): continue
                yield number, line, line[: found.start()] + new + line[found.end() :]
        for found in re.finditer(r"(?<![\w.$])\d[\d_]*(?:\.\d+)?(?![\w.])", plain):
            value = found[0].replace("_", "")
            new = str(float(value) * 1.1) if "." in value and float(value) else str(int(float(value)) + 1)
            yield number, line, line[: found.start()] + new + line[found.end() :]


def main(paths):
    jobs = [(path, *change) for path in paths for change in changes(path)]
    count = max(1, (os.cpu_count() or 1))
    home, rooms = tempfile.mkdtemp(), Queue()
    for number in range(count):
        room = f"{home}/{number}"
        os.makedirs(room)
        for part in ("Core", "Tests/CoreTests"): shutil.copytree(part, f"{room}/{part}")
        shutil.copy("Package.swift", room)
        subprocess.run(["docker", "run", "-d", "--rm", "--name", f"every-line-{number}", "-v", f"{room}:/w", "-w", "/w", "swift:6.1-noble", "sleep", "infinity"], check=True, stdout=subprocess.DEVNULL)
        rooms.put(number)

    def test(number):
        done = subprocess.run(["docker", "exec", f"every-line-{number}", "timeout", "90", "swift", "test"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        return done.returncode, done.stdout

    def attempt(job):
        path, at, before, after = job
        number = rooms.get()
        place = f"{home}/{number}/{path}"
        good = open(place, encoding="utf-8").read()
        lines = good.split("\n")
        lines[at] = after
        try:
            open(place, "w", encoding="utf-8").write("\n".join(lines))
            code, log = test(number)
        finally:
            open(place, "w", encoding="utf-8").write(good)
            rooms.put(number)
        if code == 0: return job, "MISSED"
        return job, "caught" if "Test Suite" in log or code == 124 else "does not build"

    try:
        code, log = test(0)
        if code: sys.exit("The tests fail before anything is broken:\n" + log[-2000:])
        verdicts, same = {}, no_difference()
        with ThreadPoolExecutor(count) as pool:
            for (path, at, before, after), verdict in pool.map(attempt, jobs):
                if verdict == "MISSED" and (path, before.strip(), after.strip() or "(taken out)") in same: verdict = "makes no difference"
                verdicts[verdict] = verdicts.get(verdict, 0) + 1
                if verdict == "MISSED": print(f"MISSED {path}:{at + 1}\n    {before.strip()}\n    {after.strip() or '(taken out)'}", flush=True)
    finally:
        for number in range(count): subprocess.run(["docker", "kill", f"every-line-{number}"], stdout=subprocess.DEVNULL)
        shutil.rmtree(home, ignore_errors=True)
    print(f"{len(jobs)} changes:", ", ".join(f"{count} {name}" for name, count in sorted(verdicts.items())))
    sys.exit(bool(verdicts.get("MISSED")))


if __name__ == "__main__": main(sys.argv[1:] or sorted(f"Core/{name}" for name in os.listdir("Core")))

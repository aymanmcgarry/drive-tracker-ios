#!/usr/bin/env python3
"""Lists every text a person can see, the way Apple's String Catalog names it, and checks the translations.

  ci/texts.py          prints the texts
  ci/texts.py check    fails when a translation is missing, left over, or has different blanks
"""
import json, re, sys, unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGUAGES = ["es-419", "pt-BR", "ja", "de", "fr", "es", "it", "ko", "zh-Hant", "ar"]
FORMS = {"ar": {"zero", "one", "two", "few", "many", "other"}} # languages with more ways to count than 1 and 2 have all of them in the catalog
# How two texts are put together. The English way fits everyone but Arabic, which has its own comma and "and".
JOINERS = {"%@ %@", "%@, %@", "%@ %@, %@", "%@, %@ %@", "hours and minutes"}
CATALOG = ROOT / "Translations/Localizable.xcstrings"
STORE_PAGES = ["en-US", "en-GB", "en-AU", "en-CA", "es-MX", "pt-BR", "ja", "de-DE", "fr-FR", "es-ES", "it", "ko", "zh-Hant", "ar-SA"]
PLIST = ROOT / "Translations/InfoPlist.xcstrings"
STORE = ROOT / "docs/store"
LIMITS = {"name": 30, "subtitle": 30, "keywords": 100, "description": 4000, "plan name": 30, "plan description": 45} # Apple's
FOLDERS = ["Core", "Roadquilt", "Widgets", "Later"]
# What stands before a text that nobody sees, such as a file name or the name of a symbol. Anything else needs a translation.
HIDDEN = re.compile(r"""(symbol|systemName|systemImage|id|forKey|withPurposeKey|reuseIdentifier|kind|separator|joined|of|with|path|string|format|static let \w+|let\smonthly
    |accessibilityIdentifier|appendingPathComponent|localized|hasSuffix|hasPrefix|\.custom|pathExtension\s==|uuidString\s\+|symbol\s==|square)\s*[:(=]?\s*\(?$
    |symbol\s==\s"checkmark"\s\?\s("xmark"\s:\s)?$|case\s[.\w,\s]+:\s?$|\b(heavy|bold|name)\s=\s$|default:\s$|out\s\+=\s$|out\s=\s$|let\stext\s=\s$|return\sout\s\+\s$""", re.X)
# ExampleDrive has place names only. DriveShortcuts reuses texts from elsewhere, and what people say to Siri is English until languages go live.
HIDDEN_FILES = {"Demo.swift", "DriveFiles.swift", "AppInfo.swift", "Signs.swift", "ExampleDrive.swift", "DriveShortcuts.swift"}
NUMBER = re.compile(r"(drives\.count|gray\.count|^count|^h|^m|^gray)( - \d+)?$")


def strings(source):
    """Every text in quotes with its place and what comes before it. Blanks in a text come back as \\(code)."""
    i, n = 0, len(source)
    while i < n:
        if source.startswith("//", i):
            i = source.find("\n", i)
            if i < 0: return
        elif source.startswith('#"', i):
            i = source.index('"#', i + 2) + 2
        elif source.startswith('"""', i):
            i = source.index('"""', i + 3) + 3
        elif source[i] == '"':
            start, i, parts, text = i, i + 1, [], ""
            while source[i] != '"':
                if source.startswith("\\(", i):
                    depth, j, quoted = 1, i + 2, False
                    while depth:
                        c = source[j]
                        if c == '"': quoted = not quoted
                        elif not quoted: depth += (c == "(") - (c == ")")
                        j += 1
                    parts += [text, source[i + 2:j - 1]]; text = ""; i = j
                elif source.startswith("\\u{", i):
                    j = source.index("}", i); text += chr(int(source[i + 3:j], 16)); i = j + 1
                elif source[i] == "\\":
                    text += {"n": "\n", '"': '"', "\\": "\\"}[source[i + 1]]; i += 2
                else: text += source[i]; i += 1
            i += 1
            yield start, i, parts + [text]
        else: i += 1


def texts():
    r"""Apple's name for each text, with the file it is in. \(drive.name) becomes %@ and a whole number becomes %lld."""
    found = {}
    for path in sorted(p for folder in FOLDERS for p in (ROOT / folder).rglob("*.swift")):
        if path.name in HIDDEN_FILES: continue
        source = path.read_text()
        for start, _, parts in strings(source):
            before = source[source.rfind("\n", 0, start) + 1:start]
            if not any(re.search(r"[A-Za-z]", p) for p in parts[::2]) or HIDDEN.search(before): continue
            key = "".join(p if i % 2 == 0 else "%lld" if NUMBER.search(p) else "%@" for i, p in enumerate(parts))
            found.setdefault(key, path.relative_to(ROOT).as_posix())
    return found


def blanks(text):
    """The blanks in order, so "%2$@ %1$@" counts the same as "%@ %@"."""
    found = re.findall(r"%(?:(\d)\$)?(@|lld)", text)
    return sorted((int(place or i + 1), kind) for i, (place, kind) in enumerate(found))


def spoken(entry, language):
    """The translations of one text: usually one, or one for each way of counting."""
    local = entry["localizations"].get(language, {})
    counted = local.get("variations", {}).get("plural", {})
    return {form: one["stringUnit"]["value"] for form, one in counted.items()} or {"": local.get("stringUnit", {}).get("value", "")}


def store_problems(page):
    page = {name: unicodedata.normalize("NFC", text) if isinstance(text, str) else text for name, text in page.items()}
    found = [f"{name} has {len(page[name])} characters, {limit} fit" for name, limit in LIMITS.items() if len(page[name]) > limit]
    keywords = page["keywords"].lower().split(",")
    used = re.findall(r"\w+", (page["name"] + " " + page["subtitle"]).lower())
    return found + [f"keyword {word} is used twice" for word in keywords if keywords.count(word) > 1 or word in used or word != word.strip()]


def check():
    wrong = []
    wanted = set(texts())
    catalog = json.loads(CATALOG.read_text())["strings"]
    wrong += [f"not in the catalog: {key!r}" for key in wanted - set(catalog)]
    wrong += [f"no longer in the app: {key!r}" for key in set(catalog) - wanted - JOINERS]
    for name in (CATALOG, PLIST):
        for key, entry in json.loads(name.read_text())["strings"].items():
            for words in spoken(entry, "ar").values():
                # Blanks don't count as Arabic, so a text of blanks alone would run from left to right and put "km" before the number.
                if words and not re.search(r"[\u0621-\u064a]", words) and not words.startswith("\u200f"): wrong.append(f"ar: reads from the left, start it with U+200F: {words!r}")
            if key in JOINERS: continue
            for language in LANGUAGES:
                forms = spoken(entry, language)
                if language in FORMS and name == CATALOG and "%lld" in key and "%@" not in key and set(forms) != FORMS[language]:
                    wrong.append(f"{language}: not every way of counting for {key!r}")
                for form, words in forms.items():
                    # "One drive" and "two drives" are words in Arabic, so the number can be left out there.
                    same = blanks(words) == blanks(key) or (form in ("zero", "one", "two") and not blanks(words))
                    if not words: wrong.append(f"{language}: nothing for {key!r}")
                    elif name == CATALOG and not same: wrong.append(f"{language}: other blanks in {words!r}")
    wrong += [f"top speed is never shown: {key!r}" for key in wanted if re.search(r"(?i)fastest|(top|max\w*|highest|peak) speed", key)]
    # In `Text(late ? "Nothing yet." : drive.name)` Swift takes both as plain words, so the first is never translated. It needs say("Nothing yet.").
    for path in sorted(p for folder in FOLDERS for p in (ROOT / folder).rglob("*.swift")):
        if path.name in HIDDEN_FILES: continue
        for line in path.read_text().splitlines():
            if re.search(r"""Text\(.*\? ("[^"\\]*[a-z][^"\\]*" : (?!"|nil)|(?!say\()[^":?]*[a-z][^":?]* : "[^"\\]*[a-z])""", line): wrong.append(f"{path.name}: one of these is never translated, use say(): {line.strip()}")
    # Permission texts live in project.yml, and the English ones have to be the same here.
    project = (ROOT / "project.yml").read_text()
    for key, entry in json.loads(PLIST.read_text())["strings"].items():
        if f"{key}: {entry['localizations']['en']['stringUnit']['value']}\n" not in project: wrong.append(f"project.yml has another English text for {key}")
    pages = sorted(STORE.glob("*.json"))
    wrong += [f"no store page for {name}" for name in STORE_PAGES if not (STORE / f"{name}.json").exists()]
    for path in pages: wrong += [f"{path.stem} store page: {problem}" for problem in store_problems(json.loads(path.read_text()))]
    print("\n".join(wrong) or f"{len(pages)} store pages fit. {len(wanted)} texts, all in {len(LANGUAGES)} languages")
    return bool(wrong)


if __name__ == "__main__":
    if sys.argv[1:] == ["check"]: sys.exit(check())
    for key, path in texts().items(): print(f"{path}\t{key!r}")

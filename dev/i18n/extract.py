"""Collect every English text of the game and write the ones game/data/i18n/ru.json lacks, in chunks to translate.

    python dev/i18n/extract.py [--chunk=300] [--only=spoken|text]
        -> dev/i18n/todo/<kind>_NN.json: [{"en": ..., "ctx": "who speaks / where it is used"}, ...]
    python dev/i18n/extract.py merge
        -> folds dev/i18n/done/*.json ({"en": "ru", ...}; null = not player text) into game/data/i18n/ru.json
    python dev/i18n/extract.py check
        -> lists keys whose translation lost a placeholder, tag or BBCode the English has

Sources:
  spoken  game/data/dialogue.json, voice/lines.json (the game's own list: `python voice/bake_vo.py list`), voice/film.json
  text    every other string of game/data/*.json, tr("...") / TranslationServer.translate("...") in game/scripts,
          other literals in the scripts that look like words (their line is the context), text = "..." in .tscn
Rules for translators: dev/i18n/GLOSSARY.md. How strings are marked in code: dev/i18n/RULES.md.
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
GAME = os.path.join(ROOT, "game")
TABLE = os.path.join(GAME, "data", "i18n", "ru.json")
TODO = os.path.join(HERE, "todo")
DONE = os.path.join(HERE, "done")

LIT = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
TR = re.compile(r'(?:\btr|TranslationServer\.translate|Loc\.t)\(\s*"((?:[^"\\\n]|\\.)*)"\s*[,)]')
SKIP_LINE = re.compile(r"\b(print|printerr|prints|push_warning|push_error|log_event|assert|get_node|find_child|has_node|"
                       r"is_in_group|add_to_group|get_nodes_in_group|get_first_node_in_group|load|preload|Blackbox\.\w+|"
                       r"ResourceLoader|FileAccess|DirAccess|OS\.|Engine\.|connect|emit_signal|has_method|call_deferred|"
                       r"set_meta|get_meta|has_meta|Input\.|InputMap|ProjectSettings|RegEx|compile|shader_parameter|"
                       r"set_shader_parameter|animation|anim|play\()\b")
FILES_NO_TEXT = {"loc.gd", "talk.gd"}


def unescape(s):
    return s.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8") if "\\" in s else s


def wordy(s):
    if not re.search(r"[A-Za-z]{2,}", s) or re.search(r"res://|user://|\.(gd|tscn|ogg|wav|png|glb|json|tres)\b", s):
        return False
    if s.startswith("--") or re.fullmatch(r"[a-z0-9_:./-]+", s) or re.fullmatch(r"[A-Z0-9_]+", s):
        return False                                         # ids, paths, CONSTANTS
    if re.fullmatch(r"(\[[^\]]*\]|%[-+0-9.]*[sdf]|\W)*", s):
        return False
    return " " in s.strip() or re.fullmatch(r"[A-Z][a-z]+[.!?]?", s) is not None


def strings_in(o, path=""):
    if isinstance(o, str):
        yield path, o
    elif isinstance(o, list):
        for i, x in enumerate(o):
            yield from strings_in(x, f"{path}[{i}]")
    elif isinstance(o, dict):
        for k, v in o.items():
            if not str(k).startswith("_"):
                yield from strings_in(v, f"{path}.{k}")


def collect():
    """{en: {"kind": "spoken"|"text", "ctx": str}} in a stable order."""
    out = {}

    def add(en, kind, ctx):
        en = en.strip("\n") if kind == "text" else en
        if not en.strip() or not re.search(r"[A-Za-z]", en):
            return
        if en in out:
            if kind == "spoken":
                out[en]["kind"] = "spoken"
            if len(out[en]["ctx"]) < 300 and ctx not in out[en]["ctx"]:
                out[en]["ctx"] += " | " + ctx
            return
        out[en] = {"kind": kind, "ctx": ctx}

    # spoken lines, with who says them
    d = json.load(open(os.path.join(GAME, "data", "dialogue.json"), encoding="utf-8"))
    for voice, topics in d["npcs"].items():
        for t in topics:
            add(t["ask"], "spoken", f"Newbie (the player) asks {voice}; also a dialogue option button")
            say = t["say"]
            for s in (say if isinstance(say, list) else list(say.values()) if isinstance(say, dict) else [say]):
                add(s, "spoken", f"{voice} answers: \"{t['ask']}\"")
    for v, s in d.get("greet", {}).items():
        add(s, "spoken", f"{v}, greeting")
    for f in d.get("fixed", []):
        add(f["say"], "spoken", f"{f['voice']}")
    lines = os.path.join(ROOT, "voice", "lines.json")
    if os.path.exists(lines):
        for v, s in json.load(open(lines, encoding="utf-8")):
            add(s, "spoken", v)
    for v, s, how, _lvl in json.load(open(os.path.join(ROOT, "voice", "film.json"), encoding="utf-8")):
        add(s, "spoken", f"{v} in the opening film, {how}")

    # data files: the rest of their strings
    for f in sorted(glob.glob(os.path.join(GAME, "data", "*.json"))):
        name = os.path.basename(f)
        if name in ("film_marks.json",):
            continue
        for path, s in strings_in(json.load(open(f, encoding="utf-8"))):
            if wordy(s) or path.endswith(("title", "text", "remind", "done")):
                add(s, "text", f"{name}{path}")

    # scripts
    for f in sorted(glob.glob(os.path.join(GAME, "scripts", "*.gd")) + glob.glob(os.path.join(GAME, "dev", "ui.gd"))):
        name = os.path.basename(f)
        if name in FILES_NO_TEXT:
            continue
        src = open(f, encoding="utf-8").read()
        for m in re.finditer(r'(?:const|var)\s+(\w+)\s*:?=\s*"""(.*?)"""', src, re.S):     # long notes and papers
            if not re.search(r"shader_type|uniform|void |^\s*\[", m.group(2)):
                add(unescape(m.group(2)), "text", f"{name}: the paper {m.group(1)}, read in full on screen")
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            code = line.split("#")[0] if line.count('"') % 2 == 0 and "#" in line and line.find("#") > line.rfind('"') else line
            ctx = f"{name}:{n}: {line.strip()[:150]}"
            marked = set()
            for m in TR.finditer(code):
                s = unescape(m.group(1))
                marked.add(m.group(1))
                add(s, "text", ctx)
            if SKIP_LINE.search(code) or code.lstrip().startswith(("##", "#")):
                continue
            for m in LIT.finditer(code):
                if m.group(1) in marked:
                    continue
                s = unescape(m.group(1))
                if wordy(s):
                    add(s, "text", ctx)
    for ln in open(os.path.join(HERE, "extra.txt"), encoding="utf-8"):
        if ln.strip() and not ln.startswith("#"):
            add(ln.strip(), "text", "a label or name shown on screen (HUD, PDA, menu)")
    for f in glob.glob(os.path.join(GAME, "*.tscn")) + glob.glob(os.path.join(GAME, "scenes", "*.tscn")):
        for m in re.finditer(r'^text = "((?:[^"\\]|\\.)*)"', open(f, encoding="utf-8").read(), re.M):
            add(unescape(m.group(1)), "text", os.path.basename(f))
    return out


def load_table():
    return json.load(open(TABLE, encoding="utf-8")) if os.path.exists(TABLE) else {}


def todo(chunk, only):
    table = load_table()
    skip = set(table)
    for f in glob.glob(os.path.join(DONE, "*.json")):
        skip |= set(json.load(open(f, encoding="utf-8")))
    allk = collect()
    os.makedirs(TODO, exist_ok=True)
    for f in glob.glob(os.path.join(TODO, "*.json")):
        os.remove(f)
    for kind in ("spoken", "text"):
        if only and kind != only:
            continue
        items = [{"en": k, "ctx": v["ctx"]} for k, v in allk.items() if v["kind"] == kind and k not in skip]
        for i in range(0, len(items), chunk):
            p = os.path.join(TODO, f"{kind}_{i // chunk:02d}.json")
            json.dump(items[i:i + chunk], open(p, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
        print(f"{kind}: {len(items)} to translate, {sum(1 for v in allk.values() if v['kind'] == kind)} in all")


def merge():
    table = load_table()
    n = 0
    for f in sorted(glob.glob(os.path.join(DONE, "*.json"))):
        for en, ru in json.load(open(f, encoding="utf-8")).items():
            if ru is None:
                continue
            table[en] = ru
            n += 1
    os.makedirs(os.path.dirname(TABLE), exist_ok=True)
    with open(TABLE, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(dict(sorted(table.items())), fh, ensure_ascii=False, indent=0)
    print(f"merged {n}; table has {len(table)}")


TOKENS = re.compile(r"%[-+0-9.]*[sdif]|\{[A-Za-z_]+\}|\[/?[a-z_]+[^\]]*\]|\\n|\n")


def check():
    bad = 0
    for en, ru in load_table().items():
        a, b = sorted(TOKENS.findall(en)), sorted(TOKENS.findall(ru))
        if a != b:
            bad += 1
            print(f"{a} != {b}\n  en: {en[:120]}\n  ru: {ru[:120]}")
    print(f"{bad} with different placeholders")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "merge":
        merge()
    elif args and args[0] == "check":
        check()
    else:
        o = {a.split("=")[0]: a.split("=", 1)[1] for a in args if "=" in a}
        todo(int(o.get("--chunk", 300)), o.get("--only"))

"""What happened in the player's games: fights, deaths, ammunition, reports made with F8.

    python dev/logs.py            the last session and all new reports
    python dev/logs.py 3          the last 3 sessions
    python dev/logs.py --all      also list reports already marked fixed
    python dev/logs.py --fix <report folder name>... "what was done"
                                  mark reports fixed (writes fixed.txt in each report folder)
"""
import collections, json, pathlib, sys
sys.stdout.reconfigure(encoding="utf8")
L = pathlib.Path(__file__).resolve().parent.parent / "logs"
if sys.argv[1:2] == ["--fix"]:
    *names, note = sys.argv[2:]
    for n in names:
        d = L / "reports" / pathlib.Path(n).name
        if not (d / "report.json").exists(): sys.exit(f"no report {d}")
        (d / "fixed.txt").write_text(note + "\n", "utf8")
        print("fixed:", d.name)
    sys.exit()
ALL = "--all" in sys.argv
sys.argv = [a for a in sys.argv if a != "--all"]
for f in sorted(L.glob("session_*.jsonl"))[-int(sys.argv[1]) if len(sys.argv) > 1 else -1:]:
    rows = []
    for l in f.read_text("utf8").splitlines():
        try: rows.append(json.loads(l))
        except ValueError: pass
    if not rows: continue
    st = [r for r in rows if r["ev"] == "state"]
    fps = sorted(r["fps"] for r in st) or [0]
    tot = collections.Counter()
    for r in st:
        for k in ("shots", "hits", "pm_shots", "headshots"): tot[k] += r.get(k, 0)
    print(f"== {f.name}: {(rows[-1]['t'] - rows[0]['t']) / 60:.1f} min; fps median {fps[len(fps) // 2]}, low {fps[len(fps) // 20]}; worst frame {max((r['worst_ms'] for r in st), default=0)} ms")
    print("   ", dict(tot), "accuracy %.0f%%" % (100 * tot["hits"] / max(1, tot["shots"] + tot["pm_shots"])), "| damage taken by:",
          dict(collections.Counter({k: round(sum(r["n"] for r in rows if r["ev"] == "hurt" and r["by"] == k)) for k in {r["by"] for r in rows if r["ev"] == "hurt"}})))
    for r in rows:
        if r["ev"] not in ("state", "hurt"):
            print(f"  {r['t']:7.1f}s d{r['day']} {r['clock']} {r['ev']:13}", {k: v for k, v in r.items() if k not in ("t", "day", "clock", "ev", "save")})
done = 0
for r in sorted((L / "reports").glob("*/report.json")):
    d = json.loads(r.read_text("utf8"))
    fx = r.parent / "fixed.txt"
    if fx.exists():
        done += 1
        if ALL: print(f"-- FIXED {r.parent.name}: {d['text']!r} -> {fx.read_text('utf8').strip()}")
        continue
    print(f"-- REPORT {r.parent}: {d['text']!r}\n   {d['state']}")
if done and not ALL: print(f"({done} reports already fixed: --all lists them)")

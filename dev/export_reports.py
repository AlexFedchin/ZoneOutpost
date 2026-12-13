"""Pack all unresolved F8 reports, their screenshots and session logs into one zip.

    python dev/export_reports.py              writes logs/open_reports_<date>.zip
    python dev/export_reports.py <file.zip>   writes there instead
"""
import datetime, json, pathlib, sys, zipfile

sys.stdout.reconfigure(encoding="utf8")
L = pathlib.Path(__file__).resolve().parent.parent / "logs"
reports = [r for r in sorted((L / "reports").glob("*/report.json")) if not (r.parent / "fixed.txt").exists()]
if not reports:
    sys.exit("no open reports")
out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else L / f"open_reports_{datetime.date.today()}.zip"
sessions = sorted(L.glob("session_*.jsonl"))
used, lines = set(), ["# Zone Outpost: open reports", ""]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for r in reports:
        name = r.parent.name
        text = json.loads(r.read_text("utf8"))["text"]
        lines += [f"## {name}", "", text or "(no text)", ""]
        for f in sorted(r.parent.iterdir()):
            z.write(f, f"reports/{name}/{f.name}")
            if f.suffix == ".jpg":
                lines += [f"![screenshot](reports/{name}/{f.name})", ""]
        # The session a report came from is the last one started before it.
        earlier = [s for s in sessions if s.stem.removeprefix("session_") <= name]
        if earlier:
            used.add(earlier[-1])
            lines += [f"Session log: sessions/{earlier[-1].name}", ""]
    for s in sorted(used):
        z.write(s, f"sessions/{s.name}")
    z.writestr("README.md", "\n".join(lines))
print(f"{len(reports)} open reports -> {out.resolve()} ({out.stat().st_size / 1e6:.1f} MB)")

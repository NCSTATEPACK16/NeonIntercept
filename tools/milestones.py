#!/usr/bin/env python3
"""MILESTONES.json helper: the only sanctioned way to change milestone status.

  python3 tools/milestones.py --brief            one line per session + the active milestone
  python3 tools/milestones.py S1                 S1 checklist, ends with "S1 k/m done"; exit 0 iff all done
  python3 tools/milestones.py all                every session, ends with "ALL k/m done"; exit 0 iff all done
  python3 tools/milestones.py set S1.3 in_progress
  python3 tools/milestones.py set S1.3 done      refuses unless build/verify/summary.txt ends with
                                                 "NEON_VERIFY PASS session=S1" and is newer than every code change
  python3 tools/milestones.py set S1.3 done --force "why"   records the override in the milestone notes
  python3 tools/milestones.py note S1.3 "short note"
"""
from __future__ import annotations

import json
import os
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MILESTONES = ROOT / "MILESTONES.json"
SUMMARY = ROOT / "build" / "verify" / "summary.txt"
STATUSES = ("todo", "in_progress", "done", "blocked")
CODE_DIRS = ("sim", "data", "game", "view", "ui", "audio", "platform", "shaders", "tools", "tests", "scenes")
CODE_FILES = ("project.godot", "export_presets.cfg")
SKIP_PARTS = {"node_modules", "__pycache__", ".godot", ".mcp"}


def die(msg: str, code: int = 2) -> None:
    print(f"milestones: {msg}")
    sys.exit(code)


def load() -> dict:
    try:
        data = json.loads(MILESTONES.read_text(encoding="utf-8"))
    except FileNotFoundError:
        die(f"{MILESTONES} not found")
    except json.JSONDecodeError as e:
        die(f"MILESTONES.json is not valid JSON: {e}")
    seen: set[str] = set()
    for s in data.get("sessions", []):
        for m in s.get("milestones", []):
            mid = m.get("id", "")
            if mid in seen:
                die(f"duplicate milestone id {mid}")
            seen.add(mid)
            if m.get("status") not in STATUSES:
                die(f"{mid}: invalid status {m.get('status')!r}")
            m.setdefault("notes", [])
    return data


def save(data: dict) -> None:
    fd, tmp = tempfile.mkstemp(dir=str(ROOT), prefix=".milestones.", suffix=".json")
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    os.replace(tmp, MILESTONES)


def find(data: dict, mid: str) -> tuple[dict, dict]:
    for s in data["sessions"]:
        for m in s["milestones"]:
            if m["id"] == mid:
                return s, m
    die(f"unknown milestone {mid}")
    raise AssertionError  # unreachable


def counts(session: dict) -> tuple[int, int]:
    ms = session["milestones"]
    return sum(1 for m in ms if m["status"] == "done"), len(ms)


def newest_code_file() -> tuple[float, str]:
    newest, which = 0.0, ""
    paths = [ROOT / d for d in CODE_DIRS] + [ROOT / f for f in CODE_FILES]
    for p in paths:
        if p.is_file():
            candidates = [p]
        elif p.is_dir():
            candidates = [q for q in p.rglob("*") if q.is_file() and not (SKIP_PARTS & set(q.parts))]
        else:
            continue
        for q in candidates:
            t = q.stat().st_mtime
            if t > newest:
                newest, which = t, str(q.relative_to(ROOT))
    return newest, which


def last_verify_line() -> str:
    if not SUMMARY.exists():
        return ""
    lines = [ln.strip() for ln in SUMMARY.read_text(encoding="utf-8", errors="replace").splitlines() if ln.strip()]
    return lines[-1] if lines else ""


def check_done_allowed(session_id: str) -> str | None:
    line = last_verify_line()
    if not line:
        return "no verify summary yet: run `bash tools/verify.sh --session %s`" % session_id
    if not line.startswith(f"NEON_VERIFY PASS session={session_id} "):
        return f"latest verify is not a PASS for session {session_id}: {line[:160]}"
    if " skipped=none " not in f" {line} ":
        return "the latest verify skipped gates; run it on the Mac with a display (no --no-display)"
    newest, which = newest_code_file()
    if newest > SUMMARY.stat().st_mtime + 0.5:
        return f"code changed after the last verify ({which}); re-run `bash tools/verify.sh --session {session_id}`"
    return None


def print_session(session: dict) -> bool:
    done, total = counts(session)
    print(f"{session['id']}  {session['name']}")
    for m in session["milestones"]:
        mark = {"done": "x", "in_progress": "~", "blocked": "!", "todo": " "}[m["status"]]
        print(f"  [{mark}] {m['id']}  {m['title']}  ({m['status']})")
    print(f"{session['id']} {done}/{total} done")
    return done == total


def brief(data: dict) -> None:
    active = None
    for s in data["sessions"]:
        done, total = counts(s)
        nxt = next((m for m in s["milestones"] if m["status"] != "done"), None)
        tail = f"next: {nxt['id']} {nxt['title']} ({nxt['status']})" if nxt else "complete"
        print(f"{s['id']} {done}/{total}  {tail}")
        if nxt and active is None:
            active = (s, nxt)
    if active:
        print(f"ACTIVE: session {active[0]['id']} -> {active[1]['id']} ({active[0]['prompt']})")
    else:
        print("ACTIVE: none, all sessions complete")
    line = last_verify_line()
    print(f"LAST VERIFY: {line or 'never'}")


def main(argv: list[str]) -> int:
    if not argv or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 0
    data = load()
    cmd = argv[0]
    if cmd == "--brief":
        brief(data)
        return 0
    if cmd == "all":
        ok = True
        d_all = t_all = 0
        for s in data["sessions"]:
            ok = print_session(s) and ok
            d, t = counts(s)
            d_all, t_all = d_all + d, t_all + t
            print()
        print(f"ALL {d_all}/{t_all} done")
        return 0 if d_all == t_all else 1
    if cmd.upper().startswith("S") and "." not in cmd and len(argv) == 1:
        sid = cmd.upper()
        for s in data["sessions"]:
            if s["id"] == sid:
                return 0 if print_session(s) else 1
        die(f"unknown session {cmd}")
    if cmd == "set" and len(argv) >= 3:
        mid, status = argv[1].upper(), argv[2]
        if status not in STATUSES:
            die(f"status must be one of {STATUSES}")
        session, m = find(data, mid)
        force = None
        if "--force" in argv:
            i = argv.index("--force")
            force = argv[i + 1] if i + 1 < len(argv) else ""
            if not force:
                die("--force needs a reason")
        if status == "done":
            problem = check_done_allowed(session["id"])
            if problem and force is None:
                die(f"refusing to mark {mid} done: {problem}", 1)
            if problem:
                m["notes"].append(f"FORCED done {datetime.now(timezone.utc):%Y-%m-%d}: {force} (check said: {problem})")
            else:
                m["notes"].append(f"done {datetime.now(timezone.utc):%Y-%m-%dT%H:%MZ} after: {last_verify_line()[:120]}")
        m["status"] = status
        save(data)
        done, total = counts(session)
        print(f"{mid} -> {status}")
        print(f"{session['id']} {done}/{total} done")
        return 0
    if cmd == "note" and len(argv) >= 3:
        _, m = find(data, argv[1].upper())
        m["notes"].append(" ".join(argv[2:])[:300])
        save(data)
        print(f"noted on {m['id']}")
        return 0
    die(f"unrecognised command: {' '.join(argv)}  (see --help)")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

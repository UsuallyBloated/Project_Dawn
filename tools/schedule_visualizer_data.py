# Writes docs/schedule_visualizer/schedule.json, the data behind the animated schedule page
# ("Road to the door", docs/schedule_visualizer/index.html). tools/schedule_detail.py calls
# write() at the end of every run, so the page's data is regenerated with the planner's page.
#
# It carries the plan as the generator verified it (rows with their checklist counts), plus
# the road before the plan: every row of the session index and every deploy the To-Do
# records ("DEPLOYED <date> ... build=<sha>") since HISTORY_FROM. Like every schedule page,
# it carries dates and dependencies only, never a verdict typed by hand. The one reading of
# progress, whether a milestone's lamp is lit, is worked out here on every run from the
# records themselves: the master sheet's marks (a milestone's `lights_when_parts`) or the
# deploy record (`lights_when_deployed`), never from a status written into the plan.

from __future__ import annotations

import datetime as dt
import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
OUT = REPO / "docs" / "schedule_visualizer" / "schedule.json"
SESSION_INDEX = REPO / "docs" / "session_notes" / "README.md"
CLAUDE_MD = REPO / "CLAUDE.md"
# Where the planner's first plan began; the history strip starts here whatever the plan covers.
HISTORY_FROM = dt.date(2026, 10, 5)
INDEX_ROW_RE = re.compile(r"\|\s*(\d{4}-\d\d-\d\d)\s*\|\s*\[([^\]]+)\]\([^)]*\)\s*\|\s*(.*)\|\s*$")
DEPLOYED_RE = re.compile(r"DEPLOYED (\d{4}-\d\d-\d\d)(?: (\d\d:\d\d) UTC)?")
TODO_TITLE_RE = re.compile(r"\n- \[[ x]\] \*\*([\s\S]+?)\*\*")
# The short sheet of 2026-12-28 stands where the long door_master_checklist.md stood.
MASTER_SHEET = REPO / "docs" / "playtest_notes" / "door_must_play_checklist.md"
PART_RE = re.compile(r"^##\s+Part\s+([0-9A-Z])\b")
ROW_RE = re.compile(r"^\s*- \[(.)\]")


def _plain(v):
    if isinstance(v, (dt.date, dt.datetime)):
        return v.isoformat()
    if isinstance(v, dict):
        return {k: _plain(x) for k, x in v.items() if not str(k).startswith("_")}
    if isinstance(v, list):
        return [_plain(x) for x in v]
    return v


def _clean(t: str) -> str:
    t = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", t)
    return t.replace("**", "").replace("`", "").strip()


def session_log() -> list[dict]:
    log = []
    for line in SESSION_INDEX.read_text(encoding="utf-8").splitlines():
        m = INDEX_ROW_RE.match(line)
        if not m or dt.date.fromisoformat(m.group(1)) < HISTORY_FROM:
            continue
        raw = m.group(3)
        bold = re.search(r"\*\*(.+?)\*\*", raw)
        log.append({"date": m.group(1), "file": m.group(2),
                    "head": _clean(bold.group(1)) if bold else _clean(raw)[:90], "text": _clean(raw)})
    return sorted(log, key=lambda x: x["date"])


def deploys(log: list[dict]) -> list[dict]:
    todo = CLAUDE_MD.read_text(encoding="utf-8")
    found: dict[str, dict] = {}
    for m in DEPLOYED_RE.finditer(todo):
        if dt.date.fromisoformat(m.group(1)) < HISTORY_FROM:
            continue
        b = re.search(r'build="(\w+)"', todo[m.end():m.end() + 300])
        if not b:
            continue
        titles = TODO_TITLE_RE.findall(todo[:m.start()])
        d = {"date": m.group(1), "time": m.group(2) or "", "build": b.group(1),
             "entry": re.sub(r"\s+", " ", _clean(titles[-1])) if titles else ""}
        k = d["build"]
        if k not in found or (d["date"], d["time"]) < (found[k]["date"], found[k]["time"]):
            found[k] = d
    for d in found.values():
        hits = [s for s in log if d["build"] in s["text"] and s["date"] <= d["date"]]
        d["head"] = hits[-1]["head"] if hits else d["entry"]
    return sorted(found.values(), key=lambda d: (d["date"], d["time"]))


def blank_rows_by_part(path: Path = MASTER_SHEET) -> dict[str, int]:
    """Rows still blank (`- [ ]`) in each part of the master sheet. A row marked `[x]` or
    `[-]` has been played; only a blank one is still to run."""
    out: dict[str, int] = {}
    if not path.exists():
        return out
    part = None
    for line in path.read_text(encoding="utf-8").splitlines():
        m = PART_RE.match(line)
        if m:
            part = m.group(1)
            out.setdefault(part, 0)
            continue
        m = ROW_RE.match(line)
        if m and part is not None and m.group(1) == " ":
            out[part] += 1
    return out


def lamp(m: dict, blank: dict[str, int], deployed: list[dict]) -> dict:
    """Whether a milestone's lamp is lit, from the records: every row of its parts of the
    master sheet played, or its build deployed. A milestone with no rule has no lamp reading."""
    parts = m.get("lights_when_parts")
    if parts:
        missing = [p for p in parts if p not in blank]
        if missing:
            raise SystemExit(f"{m['id']}: lights_when_parts names part(s) {', '.join(missing)}, "
                             f"which {MASTER_SHEET.name} does not have")
        left = sum(blank[p] for p in parts)
        return {"lit": left == 0, "rows_left": left, "parts": list(parts)}
    sha = m.get("lights_when_deployed")
    if sha:
        hit = next((d for d in deployed if d.get("build", "").startswith(sha)), None)
        return {"lit": hit is not None, "deployed": hit["date"] if hit else None, "build": sha}
    return {}


def write(ctx: dict, lanes: list[str], lane_label: dict, lane_who: dict) -> Path:
    plan = ctx["plan"]
    rows = []
    for r in ctx["rows"]:
        o = _plain(r)
        if "_counts" in r:
            o["open_rows"] = r["_counts"]["open"]
            o["two_seat_rows"] = r["_counts"]["open_two_seat"]
        rows.append(o)
    log = session_log()
    deployed = deploys(log)
    blank = blank_rows_by_part()
    milestones = []
    for m in ctx["milestones"].values():
        o = _plain(m)
        o.update(lamp(m, blank, deployed))
        milestones.append(o)
    data = {
        "meta": _plain(ctx["meta"]), "reconciled": ctx["today"].isoformat(), "head": ctx["head"],
        "weeks": _plain(list(ctx["weeks"].values())), "milestones": milestones,
        "rows": rows, "after": _plain(plan.get("after", [])), "risks": _plain(plan.get("risk", [])),
        "glossary": _plain(plan.get("glossary", [])), "models": _plain(plan.get("model", [])),
        "lanes": [{"id": l, "label": lane_label[l], "who": lane_who[l]} for l in lanes],
        "history_from": HISTORY_FROM.isoformat(), "log": log, "deploys": deployed,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8", newline="\n")
    return OUT

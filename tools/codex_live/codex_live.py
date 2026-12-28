"""Codex Live: run Codex (Astra) and watch it work.

  python tools/codex_live/codex_live.py run --title "Harbour crane, first version" --cwd <folder> < prompt.txt
  python tools/codex_live/codex_live.py serve            (or double-click open_codex_live.bat)

`run` starts `codex exec` and writes each event with its time to one file per run. `serve` is a
page on this computer only (127.0.0.1) that reads those files. Runs typed into the Codex panel
by hand are not recorded; the allowance gauges count them, since they come from the account.

`run` refuses to start unless the user's Codex config selects the `art` sandbox profile, and it
never passes --sandbox, which would turn that profile off.
"""
import argparse, ctypes, glob, hashlib, json, mimetypes, os, queue, re, subprocess, sys, threading, time, tomllib
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = Path(r"F:\Projects\Project_Dawn_Source")
ASTRA = SOURCE / "astra"                # the one folder Codex can write in
RUNS = SOURCE / "codex_live" / "runs"   # outside Codex's reach, so it cannot edit its own record
PORT = 8805
PROFILE = "art"
LIMITS_EVERY = 60        # seconds between allowance readings, only while a page is open
EVENTS_SHOWN = 60
RUNS_SHOWN = 24
PICTURES_SHOWN = 12
TEXT_MAX = 600


def now_ms() -> int:
    return int(time.time() * 1000)


def codex_exe() -> str:
    """The newest ChatGPT extension's own codex.exe (its folder name changes on every update)."""
    found = glob.glob(os.path.expanduser(r"~\.vscode\extensions\openai.chatgpt-*\bin\windows-x86_64\codex.exe"))
    if not found:
        sys.exit("No Codex found: is the ChatGPT extension installed in VS Code?")
    return max(found, key=os.path.getmtime)


def check_sandbox() -> str:
    """Refuse to run Codex without the closed-down profile. Returns the model's name."""
    config = tomllib.loads(Path(os.path.expanduser(r"~\.codex\config.toml")).read_text(encoding="utf8"))
    rules = config.get("permissions", {}).get(PROFILE, {}).get("filesystem", {})
    if config.get("default_permissions") != PROFILE or "sandbox_mode" in config or rules.get(":root") != "deny":
        sys.exit(f"Refused: ~/.codex/config.toml does not select the closed-down '{PROFILE}' profile.")
    return config.get("model", "?")


def clean_env() -> dict:
    """The parent's environment without anything that looks like a credential."""
    bad = re.compile(r"TOKEN|SECRET|KEY|PASSWORD|CREDENTIAL|^CLAUDE|^ANTHROPIC", re.I)
    return {k: v for k, v in os.environ.items() if not bad.search(k)}


# --- run -------------------------------------------------------------------

def run(args) -> int:
    model = args.model or check_sandbox()
    check_sandbox()
    cwd = Path(args.cwd).resolve()
    if not cwd.is_relative_to(ASTRA):
        sys.exit(f"Refused: --cwd must be inside {ASTRA}")
    cwd.mkdir(parents=True, exist_ok=True)
    prompt = sys.stdin.buffer.read().decode("utf8")
    command = [codex_exe(), "exec"]
    if args.resume:
        command += ["resume", args.resume]
    else:
        command += ["-C", str(cwd)]
    command += ["--json", "--skip-git-repo-check", "-m", model, "-c", f'model_reasoning_effort="{args.effort}"']
    for picture in args.image:
        command += ["-i", picture]
    command.append("-")
    RUNS.mkdir(parents=True, exist_ok=True)
    run_id = datetime.now().strftime("%Y%m%d_%H%M%S_") + f"{os.getpid()}"
    last = ""
    with open(RUNS / f"{run_id}.jsonl", "w", encoding="utf8", buffering=1) as log:
        def write(row):
            log.write(json.dumps({"t": now_ms(), **row}, ensure_ascii=False) + "\n")
        write({"meta": {"title": args.title, "model": model, "effort": args.effort, "cwd": str(cwd), "pid": os.getpid()}})
        child = subprocess.Popen(command, cwd=cwd, env=clean_env(), stdin=subprocess.PIPE,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace")
        code = -1
        try:
            child.stdin.write(prompt)
            child.stdin.close()
            for line in child.stdout:
                try:
                    event = json.loads(line)
                except ValueError:
                    continue
                write({"ev": event})
                if event.get("type") == "thread.started":
                    print("thread", event.get("thread_id"), flush=True)
                item = event.get("item") or {}
                if item.get("type") == "agent_message":
                    last = item.get("text", "")
            code = child.wait()
        finally:
            if child.poll() is None:
                child.kill()
            write({"end": code})
    print(last)
    return code


# --- reading the runs ------------------------------------------------------

def alive(pid: int) -> bool:
    handle = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)
    if not handle:
        return False
    code = ctypes.c_ulong()
    ctypes.windll.kernel32.GetExitCodeProcess(handle, ctypes.byref(code))
    ctypes.windll.kernel32.CloseHandle(handle)
    return code.value == 259  # STILL_ACTIVE


def short_command(text: str) -> str:
    """The command itself, without the PowerShell wrapper Codex puts round it."""
    inner = re.sub(r'^"?[^"]*powershell\.exe"?\s+-Command\s+', "", text, flags=re.I).strip()
    if len(inner) > 1 and inner[0] == inner[-1] and inner[0] in "'\"":
        inner = inner[1:-1]
    return " ".join(inner.split())[:TEXT_MAX]


def describe(event: dict):
    """(kind, text, files) for one Codex event, or None for one nobody needs to see."""
    kind, item = event.get("type", ""), event.get("item") or {}
    what = item.get("type", "")
    if kind == "turn.started":
        return "thinking", "Reading the request", []
    if kind in ("turn.failed", "error"):
        return "error", str((event.get("error") or {}).get("message") or event.get("message") or "The run failed")[:TEXT_MAX], []
    if what == "agent_message" and kind == "item.completed":
        return "message", item.get("text", "")[:TEXT_MAX], []
    if what == "reasoning" and kind == "item.completed":
        return "thinking", item.get("text", "Thinking")[:TEXT_MAX], []
    if what == "command_execution":
        text = short_command(item.get("command", ""))
        if kind == "item.started":
            return "command", text, []
        if item.get("exit_code") not in (0, None):
            return "problem", f"Exit {item['exit_code']}: {text}"[:TEXT_MAX], []
    if what == "file_change" and kind == "item.completed":
        names = [Path(c.get("path", "?")).name for c in item.get("changes", [])]
        return "file", "Saved " + ", ".join(names), names
    if "image" in what:
        return "image", "Making a picture" if kind == "item.started" else "Finished a picture", []
    if "search" in what and kind == "item.started":
        return "search", str(item.get("query", "Searching the web"))[:TEXT_MAX], []
    return None


def read_run(path: Path) -> dict | None:
    out = {"id": path.stem, "title": "", "model": "", "effort": "", "folder": "", "status": "running", "phase": "starting",
           "current": "Starting up", "started_ms": 0, "ended_ms": None, "events": [], "files": [], "commands": 0,
           "problems": 0, "message": "", "tokens": None}
    pid, last_t = 0, 0
    for line in path.read_text(encoding="utf8", errors="replace").splitlines():
        try:
            row = json.loads(line)
        except ValueError:
            continue  # the last line of a run being written
        last_t = row.get("t", last_t)
        if "meta" in row:
            meta = row["meta"]
            pid, out["started_ms"] = meta.get("pid", 0), row["t"]
            out.update(title=meta["title"], model=meta["model"], effort=meta["effort"], folder=Path(meta["cwd"]).name)
        elif "end" in row:
            out["status"], out["ended_ms"] = ("done" if row["end"] == 0 else "failed"), row["t"]
        else:
            event = row.get("ev", {})
            if event.get("type") == "turn.completed":
                use = event.get("usage", {})
                out["tokens"] = {"read": use.get("input_tokens", 0), "reused": use.get("cached_input_tokens", 0),
                                 "written": use.get("output_tokens", 0)}
            seen = describe(event)
            if not seen:
                # A finished command or tool call: the model has the turn again.
                if event.get("type") == "item.completed" and out["phase"] in ("command", "image", "search"):
                    out["phase"], out["current"] = "thinking", "Thinking"
                continue
            kind, text, files = seen
            out["events"].append({"t": row["t"], "kind": kind, "text": text})
            out["phase"], out["current"] = kind, text
            out["files"] += [f for f in files if f not in out["files"]]
            out["commands"] += kind == "command"
            out["problems"] += kind in ("problem", "error")
            if kind == "message":
                out["message"] = text
    if not out["started_ms"]:
        return None
    if out["status"] == "running" and not alive(pid):
        out["status"], out["ended_ms"] = "failed", last_t
        out["events"].append({"t": last_t, "kind": "error", "text": "The run was stopped before it finished"})
    out["events"] = out["events"][-EVENTS_SHOWN:]
    return out


# --- the allowance, asked of the account ------------------------------------

class Limits:
    value, read_at, busy = None, 0.0, threading.Lock()

    @classmethod
    def get(cls):
        if time.time() - cls.read_at > LIMITS_EVERY and cls.busy.acquire(blocking=False):
            threading.Thread(target=cls._read, daemon=True).start()
        return cls.value

    @classmethod
    def _read(cls):
        child = None
        try:
            child = subprocess.Popen([codex_exe(), "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.DEVNULL, text=True, encoding="utf8", env=clean_env(),
                                     creationflags=subprocess.CREATE_NO_WINDOW)
            lines = queue.Queue()
            threading.Thread(target=lambda: [lines.put(l) for l in child.stdout], daemon=True).start()
            for message in ({"id": 1, "method": "initialize", "params": {"clientInfo": {"name": "codex_live", "version": "1"}}},
                            {"method": "initialized"}, {"id": 2, "method": "account/rateLimits/read", "params": {}}):
                child.stdin.write(json.dumps(message) + "\n")
            child.stdin.flush()
            stop = time.time() + 15
            while time.time() < stop:
                try:
                    reply = json.loads(lines.get(timeout=1))
                except (queue.Empty, ValueError):
                    continue
                if reply.get("id") == 2:
                    found = (reply.get("result") or {}).get("rateLimits") or {}
                    windows = []
                    for part in ("primary", "secondary"):
                        w = found.get(part)
                        if w:
                            windows.append({"used_percent": w.get("usedPercent"), "window_minutes": w.get("windowDurationMins"),
                                            "resets_ms": (w.get("resetsAt") or 0) * 1000})
                    cls.value = {"plan": found.get("planType"), "windows": windows, "read_ms": now_ms()}
                    break
        except OSError:
            pass
        finally:
            if child:
                child.kill()
            cls.read_at = time.time()
            cls.busy.release()


# --- the page ---------------------------------------------------------------

def all_pictures() -> list:
    """Every picture in Astra's folder as (time made, path), newest first."""
    found = []
    for path in ASTRA.rglob("*"):
        if path.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp") and path.resolve().is_relative_to(ASTRA):
            found.append((path.stat().st_mtime, path))
    return sorted(found, reverse=True)


def pictures(found=None) -> dict:
    """The newest pictures by an id the page can ask for (never a path)."""
    return {hashlib.sha1(f"{p}{t}".encode()).hexdigest()[:16]: (p, int(t * 1000)) for t, p in (found or all_pictures())[:PICTURES_SHOWN]}


def state() -> dict:
    files = sorted(RUNS.glob("*.jsonl"), reverse=True)
    runs = [r for r in (read_run(f) for f in files[:RUNS_SHOWN]) if r]
    midnight = int(datetime.now().replace(hour=0, minute=0, second=0, microsecond=0).timestamp() * 1000)
    today = [r for r in runs if r["started_ms"] >= midnight]
    made = all_pictures()
    for r in runs:
        if r["status"] != "running" and r is not runs[0]:
            r["events"] = r["events"][-12:]
    return {"now": now_ms(), "runs": runs, "limits": Limits.get(),
            "today": {"runs": len(today), "working_ms": sum((r["ended_ms"] or now_ms()) - r["started_ms"] for r in today),
                      "files": sum(len(r["files"]) for r in today), "pictures": sum(t * 1000 >= midnight for t, _ in made)},
            "pictures": [{"id": k, "name": p.name, "piece": p.relative_to(ASTRA).parts[0], "made_ms": t}
                         for k, (p, t) in pictures(made).items()]}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        # Only this computer's own address: a web page elsewhere cannot point a name at us and read it.
        if self.headers.get("Host") not in (f"127.0.0.1:{self.server.server_port}", f"localhost:{self.server.server_port}"):
            return self.send_error(403)
        path = self.path.split("?")[0]
        if path == "/":
            return self._send((HERE / "index.html").read_bytes(), "text/html; charset=utf-8")
        if path == "/api/state":
            return self._send(json.dumps(state()).encode(), "application/json")
        if path == "/favicon.ico":  # asked for before the page has set its own icon
            return self._send(b"", "image/x-icon")
        if path.startswith("/api/picture/"):
            hit = pictures().get(path.rsplit("/", 1)[1])
            if hit:
                return self._send(hit[0].read_bytes(), mimetypes.guess_type(hit[0].name)[0] or "image/png")
        self.send_error(404)

    def _send(self, body: bytes, kind: str):
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; "
                         "img-src 'self' data:; connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


def serve(args) -> int:
    RUNS.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = f"http://127.0.0.1:{args.port}/"
    print("Codex Live:", url, "(close this window to stop it)", flush=True)
    if args.open:
        import webbrowser
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Run Codex and watch it work.")
    sub = parser.add_subparsers(dest="what", required=True)
    r = sub.add_parser("run", help="start Codex on the prompt read from stdin")
    r.add_argument("--title", required=True, help="plain words: what it is making")
    r.add_argument("--cwd", required=True, help="a folder inside Project_Dawn_Source/astra")
    r.add_argument("--effort", default="medium", choices=["low", "medium", "high", "xhigh"])
    r.add_argument("--model")
    r.add_argument("--image", action="append", default=[])
    r.add_argument("--resume", help="a thread id: carry on an earlier run")
    s = sub.add_parser("serve", help="the live page")
    s.add_argument("--port", type=int, default=PORT)
    s.add_argument("--open", action="store_true")
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf8")
    return run(args) if args.what == "run" else serve(args)


if __name__ == "__main__":
    sys.exit(main())

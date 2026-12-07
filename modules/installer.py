"""pocket-box-installer: Install and Remove for the Pocket apps, behind Pocket Core's app store.

Every Pocket app of the release is listed (apps.nix). A full box carries them all; a box that chose its
apps (Pocket Box Lite, pocket-install --bundle) carries those, listed in /var/lib/pocket-box/apps.json,
and Install of one it doesn't carry adds it there and runs pocket-box-apply, which downloads it from the
cache and switches the box over (same release, nothing else changes). An app runs only while
its marker /var/lib/pocket-box/apps/<slug> exists (the units' ConditionPathExists), so Install makes the
marker and starts the app (it then registers with Core on its own), and Remove stops it and drops the
marker. Its data stays in /var/lib/pocket-<slug>: installing it again brings everything back. Apps come
and go with the box's nightly updates; a new one starts out not installed.

This speaks the protocol of Core's installer agent (internal/installer in Pocket Core), on a unix socket
only Core's group can open, with a bearer token on top:

  GET  /v1/status            what kind of installer this is
  GET  /v1/catalog           every app the box carries, installed or not
  POST /v1/install   {slug}  → a job
  POST /v1/uninstall {slug}  → a job
  POST /v1/update            refused: apps update with the box
  POST /v1/restart   {slug}  → a job: systemctl restart pocket-<slug>, then waits for it to answer
  GET  /v1/logs?slug=&lines= its recent journal (journalctl -u pocket-<slug>, at most 2000 lines)
  GET  /v1/resources         /var/lib's disk and each app's memory (systemd's MemoryCurrent)
  GET  /v1/jobs/<id>
  POST /v1/addon     {slug, addon, enable}  an app's add-on on or off → {state, message}
  GET  /v1/addon?slug=&addon=               → {state, message}

The add-ons: "immich" for "photos" (Immich on the box for Pocket Photos). Switching one writes
options.<slug>.<addon> into apps.json (keeping everything else there) and runs pocket-box-apply, which
rebuilds the box with it; state is installing/removing while that runs, then ready/absent once the
service is running/stopped, or failed with the last line of the log.
"""
import hmac
import json
import os
import secrets
import socketserver
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler

CONFIG = json.load(open(sys.argv[1]))
T = CONFIG["tools"]
SOCKET = CONFIG["socket"]
MARKERS = CONFIG["markers"]
CATALOG = CONFIG["apps"]  # slug -> {title, version, port}
DOMAIN = CONFIG["domain"]


def token():
    for line in open(CONFIG["token_file"]):
        if line.startswith("INSTALLER_TOKEN="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("no INSTALLER_TOKEN in " + CONFIG["token_file"])


TOKEN = token()


def now():
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def public_url(slug):
    """https://<slug>.<the box's public name, or its .local domain>."""
    try:
        name = open(CONFIG["name_file"]).read().strip()
    except FileNotFoundError:
        name = ""
    return f"https://{slug}.{name or DOMAIN}"


def installed(slug):
    return os.path.exists(os.path.join(MARKERS, slug))


def carried():
    """The apps this system has (release.json); every app when that can't be read."""
    try:
        return set(json.load(open(CONFIG["release"])).get("apps", []))
    except (OSError, ValueError):
        return set(CATALOG)


def selection_doc():
    """apps.json as a whole ({} when there is none): {"apps": [...], "options": {...}}, either optional."""
    try:
        doc = json.load(open(CONFIG["selection"]))
    except (OSError, ValueError):
        return {}
    return doc if isinstance(doc, dict) else {}


def write_selection(doc):
    tmp = CONFIG["selection"] + ".tmp"
    with open(tmp, "w") as f:
        json.dump(doc, f)
    os.replace(tmp, CONFIG["selection"])


def chosen():
    apps = selection_doc().get("apps")
    return [a for a in apps if isinstance(a, str)] if isinstance(apps, list) else None


def choose(apps):
    """The box's app list; the rest of apps.json (the apps' options) stays as it is."""
    doc = selection_doc()
    doc["apps"] = sorted(set(apps))
    write_selection(doc)


def installing():
    """pocket-box-apply's progress while it fetches apps (a Lite box's first boot), else None."""
    try:
        st = json.load(open(CONFIG["apply_status"]))
    except (OSError, ValueError):
        return None
    if st.get("state") in ("downloading", "switching", "starting") and time.time() - st.get("at", 0) < 3 * 3600:
        return {k: st.get(k) for k in ("state", "message", "apps", "running", "total")}
    return None


def systemctl(*args, timeout=180):
    r = subprocess.run([T["systemctl"], *args], capture_output=True, text=True, timeout=timeout)
    return r.returncode, (r.stderr or r.stdout).strip()


def active(slug):
    return systemctl("is-active", "--quiet", f"pocket-{slug}.service")[0] == 0


_about = {"at": 0, "apps": {}}


def about():
    """Descriptions, categories and icons from the public Pocket app catalog, for the store's list.

    Only words and pictures: what runs is always the box's own build. Kept for six hours; offline
    (or if the catalog changes shape) the list simply shows the names."""
    if time.time() - _about["at"] < 6 * 3600:
        return _about["apps"]
    _about["at"] = time.time()
    try:
        req = urllib.request.Request(CONFIG["catalog_url"], headers={"User-Agent": "pocket-box-installer"})
        with urllib.request.urlopen(req, timeout=10) as r:
            doc = json.load(r)
        cat = doc.get("catalog", doc)
        if isinstance(cat, str):
            cat = json.loads(cat)
        _about["apps"] = {a["slug"]: a for a in cat.get("apps", []) if isinstance(a, dict) and "slug" in a}
    except (OSError, ValueError, KeyError, AttributeError, TypeError) as e:
        print("app catalog not read:", e, flush=True)
        _about["at"] = time.time() - 6 * 3600 + 600  # try again in ten minutes
    return _about["apps"]


def release(slug):
    app = CATALOG[slug]
    on = installed(slug)
    more = about().get(slug, {})
    return {
        "slug": slug, "name": app["title"], "repo": "", "repo_url": str(more.get("repo_url", "")),
        "description": str(more.get("description", "")), "category": str(more.get("category", "")),
        "icon": str(more.get("icon", "")), "page": str(more.get("page", "")),
        "version": app["version"], "tag": "v" + app["version"], "image": "", "container": "",
        "present": False, "available": True, "running": app["version"] if on else "",
        "updatable": False, "update_note": "updates with the box every night",
        "requires": {},
    }


jobs = {}
jobs_lock = threading.Lock()
work_lock = threading.Lock()  # one install or removal at a time


class Job:
    def __init__(self, kind, slug):
        self.id = secrets.token_hex(8)
        self.kind, self.slug = kind, slug
        self.state, self.log, self.error, self.result = "running", [], "", None
        self.started, self.ended = now(), None

    def say(self, msg):
        self.log.append(msg)
        print(self.kind, self.slug, msg, flush=True)

    def finish(self, state, error=""):
        self.state, self.error, self.ended = state, error, now()

    def view(self):
        v = {"id": self.id, "kind": self.kind, "slug": self.slug, "state": self.state, "log": list(self.log),
             "started_at": self.started}
        if self.error:
            v["error"] = self.error
        if self.result is not None:
            v["result"] = self.result
        if self.ended:
            v["ended_at"] = self.ended
        return v


# Where the SDK keeps an app's Core registration. Remove unregisters the app in Core, which revokes
# that token, and an app never enrolls again by itself with a revoked one; so these go on Remove and
# before every Install, and the app registers afresh with the box's registration key. The same files
# Core's own installer drops when it brings an app's data back (internal/installer/restore.go).
CORE_TOKEN_FILES = ("core.token", "core.token.oidc.json")


def forget_core(slug):
    gone = 0
    for f in CORE_TOKEN_FILES:
        try:
            os.remove(os.path.join(CONFIG["data_root"], f"pocket-{slug}", f))
            gone += 1
        except FileNotFoundError:
            pass
    return gone


def fetch(job):
    """Adds an app this box doesn't carry: pocket-box-apply downloads it and switches the box over."""
    slug, app = job.slug, CATALOG[job.slug]
    have = carried()
    choose((chosen() if chosen() is not None else sorted(have)) + [slug])
    forget_core(slug)
    open(CONFIG["apply_log"], "w").close()
    job.say(f"{app['title']} is not on this box yet; downloading it (this can take a few minutes)")
    done = threading.Event()

    def follow():
        seen = 0
        while not done.is_set():
            time.sleep(2)
            try:
                lines = open(CONFIG["apply_log"]).read().splitlines()
            except OSError:
                continue
            for line in lines[seen:]:
                job.say(line)
            seen = len(lines)

    t = threading.Thread(target=follow, daemon=True)
    t.start()
    code, out = systemctl("start", CONFIG["apply_unit"], timeout=3 * 3600)
    done.set()
    t.join()
    if code != 0 or slug not in carried():
        raise RuntimeError(f"{app['title']} could not be added to the box" + (f": {out[-300:]}" if out else ""))
    for _ in range(30):
        if active(slug):
            break
        time.sleep(2)
    if not active(slug):
        raise RuntimeError(f"{app['title']} was added but did not start: see journalctl -u pocket-{slug}")
    job.say(f"{app['title']} {app['version']} is running")
    job.result = {"app_url": f"http://127.0.0.1:{app['port']}", "public_url": public_url(slug),
                  "port": app["port"], "version": app["version"]}


def install(job):
    slug, app = job.slug, CATALOG[job.slug]
    if slug not in carried():
        return fetch(job)
    if chosen() is not None:
        choose(chosen() + [slug])
    os.makedirs(MARKERS, mode=0o755, exist_ok=True)
    open(os.path.join(MARKERS, slug), "w").close()
    # Core asks only for apps it doesn't know: one still running here (removed before this fix, or its
    # registration lost) is started again with a fresh registration.
    if active(slug):
        job.say(f"{app['title']} runs but is not registered with Pocket Core; starting it again")
        systemctl("stop", f"pocket-{slug}.service")
    if forget_core(slug):
        job.say("Its old Pocket Core registration is cleared, so it registers afresh")
    job.say(f"Switching {app['title']} on")
    code, out = systemctl("start", f"pocket-{slug}.service")
    if code != 0 or not active(slug):
        os.remove(os.path.join(MARKERS, slug))
        raise RuntimeError(f"{app['title']} did not start: {out[-300:] or 'see journalctl -u pocket-' + slug}")
    job.say(f"{app['title']} {app['version']} is running")
    job.result = {"app_url": f"http://127.0.0.1:{app['port']}", "public_url": public_url(slug),
                  "port": app["port"], "version": app["version"]}


def uninstall(job):
    slug, app = job.slug, CATALOG[job.slug]
    job.say(f"Switching {app['title']} off")
    systemctl("stop", f"pocket-{slug}.service")
    try:
        os.remove(os.path.join(MARKERS, slug))
    except FileNotFoundError:
        pass
    forget_core(slug)  # Core revokes it now; installing again registers afresh
    if chosen() is not None:
        choose([a for a in chosen() if a != slug])  # and the next update leaves it out
    job.say("Stopped; it no longer starts with the box. Its data stays on the box.")
    job.result = {"version": app["version"]}


# ---- Add-ons: a service an app can have on the box or not (POST/GET /v1/addon) ----
#
# Only Immich for Pocket Photos so far. Its option is apps.json's options.photos.immich; unset, it
# follows the library driver (options.photos.driver, "immich-external" when unset): on for either
# Immich driver, off for the Pocket library. The same rule as pocket.box.photos.immich in
# modules/services.nix.
PHOTO_DRIVERS = ("native", "immich-bundled", "immich-external")
ADDONS = {("photos", "immich"): {"unit": "immich-server.service", "title": "Immich"}}
addon_jobs = {}  # (slug, addon) -> {"enable", "running", "state", "message"}
addon_lock = threading.Lock()


def photos_choice(doc):
    o = doc.get("options")
    o = o.get("photos") if isinstance(o, dict) else None
    o = o if isinstance(o, dict) else {}
    driver = o.get("driver") if o.get("driver") in PHOTO_DRIVERS else "immich-external"
    immich = o["immich"] if isinstance(o.get("immich"), bool) else driver != "native"
    return driver, immich


def addon_wanted(slug, addon):
    return photos_choice(selection_doc())[1]


def addon_applied():
    """apps.json's options are the ones the running system was built with (release.json)."""
    try:
        had = json.load(open(CONFIG["release"])).get("options")
    except (OSError, ValueError, AttributeError):
        had = None
    want = selection_doc().get("options")
    return (had if isinstance(had, dict) else {}) == (want if isinstance(want, dict) else {})


def unit_state(name):
    r = subprocess.run([T["systemctl"], "is-active", name], capture_output=True, text=True, timeout=20)
    return r.stdout.strip() or "unknown"


def last_apply_line():
    try:
        lines = [ln for ln in open(CONFIG["apply_log"]).read().splitlines() if ln.strip()]
    except OSError:
        lines = []
    return lines[-1] if lines else ""


def addon_check(slug, addon):
    if (slug, addon) not in ADDONS:
        raise LookupError(f"there is no add-on {addon!r} for {slug!r} on this box")


def addon_has_app(slug):
    apps = chosen()
    return slug in (apps if apps is not None else carried())


def addon_view(slug, addon):
    """{state, message}: installing/removing while the box switches, else ready/absent/failed."""
    addon_check(slug, addon)
    info = ADDONS[(slug, addon)]
    title = info["title"]
    with addon_lock:
        job = dict(addon_jobs.get((slug, addon)) or {})
    if job.get("running"):
        return {"state": "installing" if job["enable"] else "removing", "message": job.get("message", "")}
    if job.get("state") == "failed":
        return {"state": "failed", "message": job.get("message", "")}
    want = addon_wanted(slug, addon) and addon_has_app(slug)
    now_state = unit_state(info["unit"])
    on = now_state == "active"
    if addon_applied():
        if want == on:
            return {"state": "ready" if on else "absent", "message": f"{title} is {'running' if on else 'not on this box'}"}
        if want and now_state in ("activating", "reloading"):
            return {"state": "installing", "message": f"{title} is starting"}
        if want:
            return {"state": "failed", "message": f"{title} is not running ({now_state})"}
        return {"state": "removing", "message": f"{title} is stopping"}
    # apps.json asks for a change the box hasn't made yet: pocket-box-apply is at it (or will be, by its
    # timer), unless its last run failed.
    try:
        st = json.load(open(CONFIG["apply_status"]))
    except (OSError, ValueError):
        st = {}
    if st.get("state") == "failed" and unit_state(CONFIG["apply_unit"]) != "active":
        return {"state": "failed", "message": last_apply_line() or st.get("message", "")}
    return {"state": "installing" if want else "removing", "message": st.get("message", "") if unit_state(CONFIG["apply_unit"]) == "active" else "waiting for the box to switch over"}


def addon_switch(body):
    slug, addon = str(body.get("slug", "")), str(body.get("addon", ""))
    addon_check(slug, addon)
    enable = body.get("enable")
    if not isinstance(enable, bool):
        raise ValueError("enable must be true or false")
    title = ADDONS[(slug, addon)]["title"]
    if enable and not addon_has_app(slug):
        raise FileExistsError(f"{CATALOG[slug]['title']} is not on this box, so {title} can't be added for it")
    with addon_lock:
        job = dict(addon_jobs.get((slug, addon)) or {})
    if job.get("running"):
        if job["enable"] == enable:
            return addon_view(slug, addon)
        raise FileExistsError(f"{title} is being {'added' if job['enable'] else 'removed'} right now")
    doc = selection_doc()
    driver, immich = photos_choice(doc)
    if immich == enable and addon_applied():
        cur = addon_view(slug, addon)
        if cur["state"] in ("ready", "absent"):
            with addon_lock:
                addon_jobs.pop((slug, addon), None)
            return cur
    opts = doc.get("options") if isinstance(doc.get("options"), dict) else {}
    mine = opts.get(slug) if isinstance(opts.get(slug), dict) else {}
    # The driver is written too, so a later default can't change what this box has.
    mine = {**mine, "driver": driver, addon: enable}
    doc["options"] = {**opts, slug: mine}
    write_selection(doc)
    job = {"enable": enable, "running": True, "state": "", "message": f"{'Adding' if enable else 'Removing'} {title}: switching the box over"}
    with addon_lock:
        if (addon_jobs.get((slug, addon)) or {}).get("running"):
            raise FileExistsError(f"{title} is being switched right now")
        addon_jobs[(slug, addon)] = job

    def run():
        try:
            with work_lock:  # not while an app is being installed or removed
                for _ in range(2):
                    open(CONFIG["apply_log"], "w").close()
                    code, out = systemctl("start", CONFIG["apply_unit"], timeout=3 * 3600)
                    # A run that was already going (its timer) may have read apps.json before the change.
                    if code != 0 or addon_applied():
                        break
            info = ADDONS[(slug, addon)]
            for _ in range(60 if code == 0 else 0):  # a failed switch went back: nothing to wait for
                s = unit_state(info["unit"])
                if (s == "active") == enable and s not in ("activating", "deactivating", "reloading"):
                    break
                time.sleep(5)
            s = unit_state(info["unit"])
            if addon_applied() and (s == "active") == enable:
                state, msg = ("ready", f"{title} is running") if enable else ("absent", f"{title} is off the box; its data stays")
            else:
                state = "failed"
                msg = last_apply_line() or out[-300:] or f"{title} is {s}"
        except Exception as e:  # noqa: BLE001 - every failure ends with its reason
            state, msg = "failed", str(e)
        print("addon", slug, addon, enable, state, msg, flush=True)
        with addon_lock:
            addon_jobs[(slug, addon)] = {"enable": enable, "running": False, "state": state, "message": msg}

    threading.Thread(target=run, daemon=True).start()
    return {"state": "installing" if enable else "removing", "message": job["message"]}


MAX_LOG_LINES, DEFAULT_LOG_LINES, MAX_LOG_BYTES = 2000, 200, 1 << 20


def unit(slug):
    return f"pocket-{slug}.service"


def answers(port, timeout=90):
    """Waits until the app answers /healthz on loopback (anything below 500 counts)."""
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/healthz", timeout=4):
                return True
        except urllib.error.HTTPError as e:
            if e.code < 500:
                return True
        except OSError:
            pass
        time.sleep(2)
    return False


def restart(job):
    slug, app = job.slug, CATALOG[job.slug]
    job.say(f"Restarting {app['title']}")
    code, out = systemctl("restart", unit(slug), timeout=120)
    if code != 0:
        raise RuntimeError(f"{app['title']} did not restart: {out[-300:] or 'see journalctl -u pocket-' + slug}")
    job.say("Waiting for it to answer")
    if not answers(app["port"]):
        raise RuntimeError(f"{app['title']} restarted but does not answer yet: see its log")
    job.say(f"{app['title']} is up again")
    job.result = {"port": app["port"], "version": app["version"]}


def clamp_lines(raw):
    try:
        n = int(raw)
    except (TypeError, ValueError):
        return DEFAULT_LOG_LINES
    return DEFAULT_LOG_LINES if n <= 0 else min(n, MAX_LOG_LINES)


def logs(slug, lines):
    """The app's recent journal lines, oldest first, the newest MAX_LOG_BYTES at most."""
    if slug != "core" and slug not in CATALOG:
        raise LookupError(f"there is no app {slug!r} on this box")
    r = subprocess.run([T["journalctl"], "-u", unit(slug), "-n", str(lines), "-o", "short-iso", "--no-pager", "-q"],
                       capture_output=True, text=True, timeout=20, errors="replace")
    if r.returncode != 0:
        raise RuntimeError((r.stderr or "journalctl failed").strip()[-300:])
    out = r.stdout.rstrip("\n").split("\n") if r.stdout.strip() else []
    out = out[-lines:]
    size, cut = 0, False
    for i in range(len(out) - 1, -1, -1):
        size += len(out[i].encode()) + 1
        if size > MAX_LOG_BYTES:
            out, cut = out[i + 1:], True
            break
    return {"slug": slug, "source": f"journalctl -u {unit(slug)}", "lines": out, "truncated": cut}


def resources():
    """/var/lib's disk (where every app keeps its data) and the memory of each running app."""
    res = {"apps": []}
    try:
        st = os.statvfs(CONFIG["data_root"])
        res["disk"] = {"path": CONFIG["data_root"], "total_bytes": st.f_blocks * st.f_frsize,
                       "free_bytes": st.f_bavail * st.f_frsize}
    except OSError:
        pass
    slugs = ["core"] + sorted(CATALOG)
    try:
        r = subprocess.run([T["systemctl"], "show", "--property=Id,MemoryCurrent", *[unit(s) for s in slugs]],
                           capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.SubprocessError):
        return res
    for block in r.stdout.split("\n\n"):
        props = dict(line.split("=", 1) for line in block.splitlines() if "=" in line)
        name, mem = props.get("Id", ""), props.get("MemoryCurrent", "")
        if name.startswith("pocket-") and name.endswith(".service") and mem.isdigit() and int(mem) < 1 << 60:
            res["apps"].append({"slug": name[len("pocket-"):-len(".service")], "memory_bytes": int(mem)})
    return res


def start(kind, body):
    slug = str(body.get("slug", ""))
    if slug == "core":
        raise PermissionError("Pocket Core is always on")
    if slug not in CATALOG:
        raise LookupError(f"there is no app {slug!r} on this box")
    if kind == "restart" and not installed(slug):
        raise FileExistsError(f"{CATALOG[slug]['title']} is not installed on this box")
    job = Job(kind, slug)
    with jobs_lock:
        if any(j.slug == slug and j.state == "running" for j in jobs.values()):
            raise FileExistsError(f"something else is being done to {CATALOG[slug]['title']} right now")
        jobs[job.id] = job

    def run():
        try:
            {"install": install, "uninstall": uninstall, "restart": restart}[kind](job)
            job.finish("done")
        except Exception as e:  # noqa: BLE001 - every failure ends the job with its reason
            job.say(str(e))
            job.finish("failed", str(e))

    def go():
        if kind == "restart":  # changes nothing on disk: runs next to an install, never on the same app
            return run()
        with work_lock:
            run()

    threading.Thread(target=go, daemon=True).start()
    return job.view()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        print(self.command, self.path, fmt % args, flush=True)

    def reply(self, code, body):
        raw = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(n) or b"{}") if n else {}

    def route(self):
        m, p = self.command, self.path.split("?")[0]
        if m == "GET" and p == "/v1/status":
            return 200, {"owner": "pocket-box", "apps_dir": "/var/lib", "archive_dir": "",
                         "public_url": public_url("{slug}"), "proxy": False, "source": "box",
                         "source_url": "", "platform": CONFIG["platform"], "installing": installing()}
        if m == "GET" and p == "/v1/catalog":
            return 200, {"apps": [release(s) for s in sorted(CATALOG, key=lambda s: CATALOG[s]["title"].lower())]}
        if m == "POST" and p == "/v1/install":
            return 202, start("install", self.body())
        if m == "POST" and p == "/v1/uninstall":
            return 202, start("uninstall", self.body())
        if m == "POST" and p == "/v1/restart":
            return 202, start("restart", self.body())
        if m == "GET" and p == "/v1/logs":
            q = urllib.parse.parse_qs(self.path.partition("?")[2])
            return 200, logs(q.get("slug", [""])[0], clamp_lines(q.get("lines", [""])[0]))
        if m == "GET" and p == "/v1/resources":
            return 200, resources()
        if m == "POST" and p == "/v1/addon":
            return 200, addon_switch(self.body())
        if m == "GET" and p == "/v1/addon":
            q = urllib.parse.parse_qs(self.path.partition("?")[2])
            return 200, addon_view(q.get("slug", [""])[0], q.get("addon", [""])[0])
        if m == "POST" and p == "/v1/update":
            return 409, {"error": "Apps on a Pocket Box update with the box every night"}
        if m == "GET" and p.startswith("/v1/jobs/"):
            with jobs_lock:
                job = jobs.get(p.rsplit("/", 1)[1])
            if not job:
                raise LookupError("no such job")
            return 200, job.view()
        raise LookupError("not found")

    def dispatch(self):
        auth = self.headers.get("Authorization", "")
        if not hmac.compare_digest(auth.encode(), ("Bearer " + TOKEN).encode()):
            return self.reply(401, {"error": "wrong installer token"})
        # /v1/addon answers its errors in its own shape too: {state: failed, message}.
        addon = self.path.startswith("/v1/addon")

        def extra(e):
            return {"state": "failed", "message": str(e)} if addon else {}
        try:
            self.reply(*self.route())
        except LookupError as e:
            self.reply(404, {"error": str(e), **extra(e)})
        except PermissionError as e:
            self.reply(403, {"error": str(e), **extra(e)})
        except FileExistsError as e:
            self.reply(409, {"error": str(e), **extra(e)})
        except ValueError as e:
            self.reply(400, {"error": str(e), **extra(e)})
        except (RuntimeError, OSError, subprocess.SubprocessError) as e:
            self.reply(502, {"error": str(e), **extra(e)})

    do_GET = do_POST = dispatch


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True


def prune():
    """Forgets finished jobs after a day."""
    while True:
        time.sleep(3600)
        cut = time.time() - 86400
        with jobs_lock:
            for k in [k for k, j in jobs.items() if j.ended and datetime.fromisoformat(j.ended.replace("Z", "+00:00")).timestamp() < cut]:
                del jobs[k]


if os.path.exists(SOCKET):
    os.remove(SOCKET)
srv = Server(SOCKET, Handler)
os.chmod(SOCKET, 0o660)
threading.Thread(target=prune, daemon=True).start()
print("listening on", SOCKET, "with", len(CATALOG), "apps", flush=True)
srv.serve_forever()

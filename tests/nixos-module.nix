# Pocket on someone's own NixOS (nixosModules.pocket): apps Pocket Core installs and updates live in
# their own Nix profiles, so a rebuild never undoes them; a rebuild only ever moves them up to its
# release's version. The apps are stand-ins (a few lines of Python answering /healthz and /version),
# so the test runs offline and in a minute or two:
#
#   nix build -L .#checks.x86_64-linux.nixos-module
{ self, pkgs, lib }:

let
  catalog = import ../apps.nix { inherit lib; };

  # An app that answers like a Pocket app. `broken` exits after spoiling its data, like a release
  # whose migration goes wrong.
  fake = { pname, version, broken ? false }: pkgs.runCommand "${pname}-${version}" { } ''
    mkdir -p $out/bin
    cat > $out/bin/${pname} <<'EOF'
    #!${pkgs.python3}/bin/python3
    import http.server, os, sys
    data = os.environ["DATA_DIR"]
    with open(os.path.join(data, "seen"), "a") as f:
        f.write("${version}\n")
    if ${if broken then "True" else "False"}:
        open(os.path.join(data, "data.txt"), "w").write("spoiled by ${version}")
        sys.exit(1)
    if not os.path.exists(os.path.join(data, "data.txt")):
        open(os.path.join(data, "data.txt"), "w").write("made by ${version}")
    class H(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body = b"${version}" if self.path == "/version" else b"ok"
            self.send_response(200); self.end_headers(); self.wfile.write(body)
        def log_message(self, *a): pass
    http.server.HTTPServer(("127.0.0.1", int(os.environ["PORT"])), H).serve_forever()
    EOF
    chmod +x $out/bin/${pname}
  '';
  fakes = lib.mapAttrs (_: app: fake { inherit (app) pname version; }) catalog;

  notes = catalog.notes;
  notesOld = fake { inherit (notes) pname; version = "0.0.1"; };
  notesPinned = fakes.notes;
  notesNew = fake { inherit (notes) pname; version = "99.0.0"; };
  notesBroken = fake { inherit (notes) pname; version = "100.0.0"; broken = true; };

  release = version: path: pkgs.writeText "release.json" (builtins.toJSON { notes = { inherit version path; }; });
in
pkgs.testers.runNixOSTest {
  name = "pocket-nixos-module";

  nodes.machine = { config, ... }: {
    imports = [ self.nixosModules.pocket ];

    services.pocket = {
      enable = true;
      domain = "pocket.test";
      proxy.mode = "none";
      # Habits is this person's own: in their configuration, Core leaves it alone.
      apps = [ "habits" ];
      packages = lib.mkForce fakes;
      # The "release flake": a file the test rewrites.
      appUpdates.releaseFile = "/var/lib/pocket-test/release.json";
    };
    # No cache in a VM without network.
    pocket.box.updates.cache = { url = lib.mkForce null; publicKey = lib.mkForce null; };

    virtualisation.additionalPaths = [ notesOld notesPinned notesNew notesBroken ];
    virtualisation.memorySize = 2048;

    # A rebuild whose release has Notes at its catalog version: Core's older install moves up.
    specialisation.pinned.configuration = {
      pocket.box.appUpdates.pinnedPaths.notes = notesPinned;
    };
    # A later rebuild: one more declared app, the same release.
    specialisation.more.configuration = {
      services.pocket.apps = [ "habits" "tasks" ];
      pocket.box.appUpdates.pinnedPaths.notes = notesPinned;
    };
  };

  testScript = ''
    import json, shlex

    def api(method, path, body=None):
        cmd = "curl -s --unix-socket /run/pocket-box-installer/installer.sock -H \"Authorization: Bearer $(sed -n 's/^INSTALLER_TOKEN=//p' /var/lib/pocket-box/installer.env)\" -X " + method
        if body is not None:
            cmd += " -H 'Content-Type: application/json' -d " + shlex.quote(json.dumps(body))
        cmd += " -w '\\n%{http_code}' http://agent" + path
        out = machine.succeed(cmd).rsplit("\n", 1)
        return int(out[1]), (json.loads(out[0]) if out[0].strip() else None)

    def job(code_body):
        code, body = code_body
        assert code == 202, f"not started: {code} {body}"
        for _ in range(240):
            _, j = api("GET", "/v1/jobs/" + body["id"])
            if j["state"] != "running":
                print("\n".join(j["log"]))
                return j
            machine.sleep(1)
        raise Exception("job did not end")

    def version(port):
        machine.wait_until_succeeds(f"curl -sf http://127.0.0.1:{port}/healthz", timeout=60)
        return machine.succeed(f"curl -sf http://127.0.0.1:{port}/version").strip()

    def release(path):
        machine.succeed(f"cp {path} /var/lib/pocket-test/release.json")

    notes_port = ${toString notes.port}
    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("pocket-box-installer.service")
    machine.succeed("mkdir -p /var/lib/pocket-test")
    release("${release "0.0.1" notesOld}")

    with subtest("declared apps always run and are Nix's"):
        machine.wait_for_unit("pocket-habits.service")
        code, cat = api("GET", "/v1/catalog?refresh=1")
        apps = {a["slug"]: a for a in cat["apps"]}
        assert apps["habits"]["managed"] == "nix" and apps["habits"]["running"], apps["habits"]
        assert apps["watch"]["managed"] == "nix" and apps["watch"]["available"] is False, apps["watch"]
        assert apps["notes"]["managed"] == "" and not apps["notes"]["running"], apps["notes"]
        assert api("POST", "/v1/uninstall", {"slug": "habits"})[0] == 403
        assert api("POST", "/v1/update", {"slug": "habits"})[0] == 403
        assert api("POST", "/v1/install", {"slug": "watch"})[0] == 403

    with subtest("Core installs an app into its own profile"):
        j = job(api("POST", "/v1/install", {"slug": "notes"}))
        assert j["state"] == "done", j
        assert version(notes_port) == "0.0.1"
        machine.succeed("test -L /nix/var/nix/profiles/pocket-apps/notes")
        machine.succeed("test -e /var/lib/pocket-box/apps/notes")

    with subtest("a rebuild moves it up to its release, never down"):
        machine.succeed("/run/booted-system/specialisation/pinned/bin/switch-to-configuration test")
        machine.wait_until_succeeds(f"curl -sf http://127.0.0.1:{notes_port}/version | grep -qx '${notes.version}'", timeout=120)

    with subtest("Update: the newest release, while the data stays"):
        release("${release "99.0.0" notesNew}")
        api("GET", "/v1/catalog?refresh=1")
        j = job(api("POST", "/v1/update", {"slug": "notes"}))
        assert j["state"] == "done" and j["result"]["version"] == "99.0.0", j
        assert version(notes_port) == "99.0.0"
        machine.succeed("ls /var/lib/pocket-box/update-backups/notes | grep -q .")

    with subtest("a failed update goes back, data and all"):
        before = machine.succeed("cat /var/lib/pocket-notes/data.txt")
        release("${release "100.0.0" notesBroken}")
        j = job(api("POST", "/v1/update", {"slug": "notes"}))
        assert j["state"] == "failed", j
        machine.wait_until_succeeds(f"curl -sf http://127.0.0.1:{notes_port}/version | grep -qx 99.0.0", timeout=60)
        assert machine.succeed("cat /var/lib/pocket-notes/data.txt") == before, "data not restored"

    with subtest("a rebuild keeps what Core installed"):
        machine.succeed("/run/booted-system/specialisation/more/bin/switch-to-configuration test")
        machine.wait_for_unit("pocket-tasks.service")
        machine.wait_for_unit("pocket-box-installer.service")
        machine.sleep(15)  # settle() runs after the installer starts
        assert version(notes_port) == "99.0.0"
        machine.succeed("test -e /var/lib/pocket-box/apps/notes")

    with subtest("Remove: stopped, profile gone, data kept"):
        j = job(api("POST", "/v1/uninstall", {"slug": "notes"}))
        assert j["state"] == "done", j
        machine.fail("systemctl is-active pocket-notes.service")
        machine.fail("test -e /nix/var/nix/profiles/pocket-apps/notes")
        machine.fail("test -e /var/lib/pocket-box/apps/notes")
        machine.succeed("test -s /var/lib/pocket-notes/data.txt")
  '';
}

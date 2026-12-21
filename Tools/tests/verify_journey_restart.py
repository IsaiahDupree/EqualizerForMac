#!/usr/bin/env python3
"""Run the real tracker across independent sandboxed Mac launches, entirely locally."""
import http.server
import json
import os
from pathlib import Path
import platform
import plistlib
import secrets
import subprocess
import tempfile
import threading
import uuid

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "Sources/SonanceEQ"


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def build(work, debug):
    identity = "com.isaiahdupree.SonanceEQ.RestartCheck." + uuid.uuid4().hex
    base = work / ("Debug.app" if debug else "Release.app") / "Contents"
    binary = base / "MacOS" / "JourneyRestart"
    binary.parent.mkdir(parents=True)
    (base / "Info.plist").write_bytes(plistlib.dumps(dict(
        CFBundleIdentifier=identity, CFBundleName="Journey Restart Check", CFBundleVersion="1",
        CFBundleExecutable=binary.name, CFBundlePackageType="APPL", CFBundleShortVersionString="1.0")))
    constants = work / "Subsystem.swift"
    declaration, = [line for line in (SOURCE / "App/SonanceEQApp.swift").read_text().splitlines()
                    if line.startswith("let kSubsystem = ")]
    constants.write_text(declaration + "\n")
    licensing = SOURCE / "Licensing"
    files = [licensing / (name + ".swift") for name in
             ("LicenseConfig", "StorePurchaseEvidence", "PurchaseEventTracker", "ProductJourneyTracker")]
    command = ["xcrun", "swiftc", "-j1", "-parse-as-library", "-target", platform.machine() + "-apple-macosx14.4",
               "-module-cache-path", work / "Modules", "-o", binary, constants, *files,
               Path(__file__).with_name("JourneyRestartProbe.swift")]
    subprocess.run(command + (["-D", "DEBUG"] if debug else ["-O"]), check=True, timeout=55)
    subprocess.run(["codesign", "--sign", "-", "--options", "runtime", "--timestamp=none", "--entitlements",
                    SOURCE / "Resources/SonanceEQ-MAS.entitlements", base.parent], check=True, timeout=10)
    subprocess.run(["codesign", "--verify", "--strict", base.parent], check=True, timeout=10)
    return binary


def exercise(binary, server, debug):
    procs = set()
    phases = []

    def launch(phase, argument=0):
        result = subprocess.run([binary, phase, str(argument)], text=True, input=server.token + "\n",
                                capture_output=True, timeout=12)
        require(result.returncode == 0, phase + " failed " + result.stdout[:130] + result.stderr[:350])
        require("Path not accessible" not in result.stderr, "preferences path inaccessible")
        row = json.loads(result.stdout)
        require(row["phase"] == phase and row["pid"] not in procs, "expected a new process")
        procs.add(row["pid"])
        phases.append([phase, row["queued"]])
        return row

    launch("clean")
    start = launch("join")
    again = launch("return")
    expected = ["first_consented_session", "eq_finderOpened", "return_session", "eq_resultsFound"]
    require(start["subject"] == again["subject"] and start["ids"] == again["ids"][:2], "lost identity")
    require(again["events"] == expected and len(set(again["ids"])) == 4, "wrong events")
    if debug:
        failed = launch("reject", server.server_port)
        require(failed["ids"] == again["ids"], "lost retry queue")
        accepted = launch("accept", server.server_port)
        require(accepted["subject"] == start["subject"], "consent period changed")
        require([path for path, _ in server.sent] == ["/reject", "/accept"], "unexpected delivery count")
        a, b = [batch for _, batch in server.sent]
        require(a == b and [event["event"] for event in a] == expected, "retry content changed")
        require([e["uuid"] for e in a] == [i.lower() for i in again["ids"]], "retry identifiers changed")
        require(all(e["distinct_id"] == again["subject"].lower() and e["properties"]["is_test"] is True
                    and e["properties"]["revenue_verified"] is False for e in a), "invalid evidence")
    launch("withdraw", 0 if debug else 4)
    launch("clean")
    new = launch("rejoin")
    require(new["subject"] != start["subject"] and new["events"] == expected[:2], "reused consent")
    launch("withdraw", 2)
    launch("clean")
    print(json.dumps({"mode": "debug_loopback" if debug else "optimized_offline", "processes": len(procs),
                      "phase_and_queue_size": phases, "result": "passed"}), flush=True)


class Receiver(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        self.connection.settimeout(4)
        length = int(self.headers.get("Content-Length", "0"))
        if not 0 < length <= 262144 or self.path not in ("/accept", "/reject"):
            return self.send_error(400)
        body = json.loads(self.rfile.read(length))
        if body.get("api_key") != self.server.token:
            return self.send_error(401)
        self.server.sent.append((self.path, body["batch"]))
        self.send_response(403 if self.path == "/reject" else 202)
        self.end_headers()


def main():
    os.umask(0o077)
    with tempfile.TemporaryDirectory(prefix="sonance-restart-") as tmp, \
            http.server.HTTPServer(("127.0.0.1", 0), Receiver) as server:
        server.sent = []
        server.token = secrets.token_hex(24)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            for debug in (False, True):
                exercise(build(Path(tmp), debug), server, debug)
        finally:
            server.shutdown()
            thread.join(timeout=3)


if __name__ == "__main__":
    main()

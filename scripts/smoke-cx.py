#!/usr/bin/env python3
"""Run after scripts/build.sh in a logged-in macOS GUI session.

Exercise recovery with a disposable launchd service. No real login, power
transition, display trial, or installed LaunchAgent is involved.
"""

import json
import os
import plistlib
import re
import subprocess
import tempfile
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RESCUE = ROOT / "dist/ScreenSalvage CX.app/Contents/MacOS/Rescue"
DOMAIN = f"gui/{os.getuid()}"
THROTTLE = 2


def launchctl(*args, check=True):
    return subprocess.run(
        ["/bin/launchctl", *args], text=True, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, check=check, timeout=10,
    )


def until(description, probe, timeout=25):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        result = probe()
        if result:
            return result
        time.sleep(0.2)
    raise AssertionError(f"Timed out waiting for {description} after {timeout}s")


class SmokeJob:
    def __init__(self, root):
        self.label = f"org.praxstack.ScreenSalvageCX.smoke.{uuid.uuid4().hex}"
        self.target = f"{DOMAIN}/{self.label}"
        self.plist = root / f"{self.label}.plist"

    def status(self):
        report = launchctl("print", self.target).stdout
        return dict(re.findall(r"^\s*(pid|runs|last exit code) = (\S+)", report, re.M))

    def ready(self, run, previous=None):
        def probe():
            try:
                pid = int((self.state / "ready").read_text().strip())
            except (FileNotFoundError, ValueError):
                return None
            if pid <= 1 or pid == previous:
                return None
            status = self.status()
            if status.get("pid") == str(pid) and status.get("runs") == str(run):
                return pid

        return until(f"ready controller on launch {run}", probe)

    def signal(self, pid, name):
        # Address the service, never a raw PID that could have been recycled.
        process = subprocess.check_output(
            ["/bin/ps", "-ww", "-p", str(pid), "-o", "uid=", "-o", "command="],
            text=True,
        ).strip().split(maxsplit=1)
        if (process != [str(os.getuid()), " ".join(self.argv)]
                or self.status().get("pid") != str(pid)):
            raise AssertionError(f"Refusing {name} for unverified PID {pid}")
        launchctl("kill", name, self.target)

    def expect_stopped(self, runs):
        expected = {"runs": str(runs), "last exit code": "0"}
        until("successful exit without a PID", lambda: self.status() == expected)
        # The run count also catches short-lived restarts between observations.
        time.sleep(2 * THROTTLE + 1)
        actual = self.status()
        if actual != expected:
            raise AssertionError(f"Unexpected relaunch or exit status: {actual}")

    def recovery(self):
        first = self.ready(1)
        print(f"PASS RunAtLoad reached ready PID {first}", flush=True)
        self.signal(first, "SIGKILL")
        second = self.ready(2, first)
        print(f"PASS crash recovery reached PID {second}", flush=True)
        self.signal(second, "SIGSTOP")
        third = self.ready(3, second)
        print(f"PASS hang recovery reached PID {third}", flush=True)
        self.signal(third, "SIGKILL")
        until("restart guard", (self.state / "blocked").is_file)
        self.expect_stopped(4)
        print("PASS fourth launch blocked and stayed stopped", flush=True)

    def damaged_history(self):
        pid = self.ready(1)
        primary = self.state / "starts.json"
        invalid = self.state / "starts.json.invalid"
        if invalid.read_bytes() != b"{" or (self.state / "resume-v1.json").exists():
            raise AssertionError("Corruption must be archived and automatic resume disabled")
        if len(json.loads(primary.read_text())["starts"]) != 1:
            raise AssertionError("Repair did not charge the first launch")
        print(f"PASS malformed history reached standby PID {pid}, disarmed and archived", flush=True)
        for run in (2, 3):
            primary.write_bytes(b"{")
            self.signal(pid, "SIGKILL")
            pid = self.ready(run, pid)
            if len(json.loads(primary.read_text())["starts"]) != run:
                raise AssertionError("Repair reset the restart limit")
        primary.write_bytes(b"{")
        self.signal(pid, "SIGKILL")
        until("guard after repeated corruption", (self.state / "blocked").is_file)
        self.expect_stopped(4)
        print("PASS repeated damage retained the restart limit", flush=True)

    def clean_quit(self):
        pid = self.ready(1)
        (self.state / "quit").touch()
        self.expect_stopped(1)
        print(f"PASS re-bootstrap reached PID {pid}, clean quit stayed stopped", flush=True)

    def run(self, scenario):
        self.state = self.plist.parent / scenario.__name__
        self.state.mkdir()
        if scenario == self.damaged_history:
            (self.state / "starts.json").write_bytes(b"{")
            (self.state / "resume-v1.json").write_bytes(b"fixture")
        self.argv = [str(RESCUE), "--cx-smoke", str(self.state)]
        self.plist.write_bytes(plistlib.dumps({
            "Label": self.label,
            "ProgramArguments": self.argv,
            "RunAtLoad": True,
            "KeepAlive": {"SuccessfulExit": False},
            "ThrottleInterval": THROTTLE,
            "LimitLoadToSessionType": "Aqua",
            "StandardErrorPath": str(self.state / "stderr"),
        }))
        try:
            launchctl("bootstrap", DOMAIN, self.plist)
            scenario()
        except Exception:
            print(launchctl("print", self.target, check=False).stdout)
            log = self.state / "stderr"
            if log.exists():
                print(log.read_text(errors="replace")[-2000:])
            raise
        finally:
            result = launchctl("bootout", self.target, check=False)
            if result.returncode not in (0, 113):  # 113 = service not found
                raise RuntimeError(f"bootout {self.target} failed: {result.stderr}")
            until("bootout", lambda: launchctl("print", self.target, check=False).returncode == 113)


def main():
    # Older builds treat an unknown argument as a normal interactive launch.
    if not os.access(RESCUE, os.X_OK) or any(
        source.stat().st_mtime_ns > RESCUE.stat().st_mtime_ns
        for source in (ROOT / "Sources").rglob("*.swift")
    ):
        raise SystemExit("Missing or stale release. Run scripts/build.sh first.")
    with tempfile.TemporaryDirectory(prefix="ScreenSalvageCX-smoke-") as tmp:
        job = SmokeJob(Path(tmp).resolve())
        print(f"Testing {job.target}", flush=True)
        job.run(job.recovery)
        job.run(job.clean_quit)
        job.run(job.damaged_history)


if __name__ == "__main__":
    main()

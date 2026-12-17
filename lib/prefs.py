#!/usr/bin/env python3
"""Capture an app's macOS preferences (a `defaults` domain) to a checked-in JSON
file, and apply that file to another machine.

  prefs.py capture DOMAIN FILE   write this machine's settings to FILE
  prefs.py apply   DOMAIN FILE   write FILE's settings into this machine's prefs
  prefs.py diff    DOMAIN FILE   list keys that differ; exit 1 if any do

FILE is JSON:

  {
    "skip":   ["NS*", "Workspace.lastFocusedSession", ...],
    "values": {"Workspace.appearance": "dark", ...}
  }

`skip` holds glob patterns for per-machine state (window frames, update checks,
caches). Capture keeps every other key, so a setting changed in the app for the
first time is picked up without editing rig; edit `skip` by hand when per-machine
state slips in. Apply only writes the keys in `values` and leaves the rest of the
domain alone.

Plist types JSON lacks are tagged: {"$json": ...} for data that holds JSON (Rex
stores custom themes this way; kept readable so diffs make sense),
{"$data": "<base64>"} for other data, {"$date": "<ISO 8601>"} for dates.

Uses only the standard library: runs on macOS's /usr/bin/python3 (3.9).
"""
import base64
import datetime
import fnmatch
import json
import os
import plistlib
import subprocess
import sys
import tempfile

DEFAULT_SKIP = ["NS*", "SU*"]


def read_domain(domain):
    out = subprocess.run(["defaults", "export", domain, "-"],
                         check=True, capture_output=True).stdout
    return plistlib.loads(out) if out.strip() else {}


def to_json(value):
    if isinstance(value, bytes):
        try:
            return {"$json": json.loads(value.decode("utf-8"))}
        except (UnicodeDecodeError, ValueError):
            return {"$data": base64.b64encode(value).decode("ascii")}
    if isinstance(value, datetime.datetime):
        return {"$date": value.isoformat()}
    if isinstance(value, dict):
        return {k: to_json(v) for k, v in value.items()}
    if isinstance(value, list):
        return [to_json(v) for v in value]
    return value


def from_json(value):
    if isinstance(value, dict):
        if len(value) == 1:
            tag, inner = next(iter(value.items()))
            if tag == "$json":
                return json.dumps(inner, separators=(",", ":")).encode("utf-8")
            if tag == "$data":
                return base64.b64decode(inner)
            if tag == "$date":
                return datetime.datetime.fromisoformat(inner)
        return {k: from_json(v) for k, v in value.items()}
    if isinstance(value, list):
        return [from_json(v) for v in value]
    return value


def skipped(key, patterns):
    return any(fnmatch.fnmatchcase(key, p) for p in patterns)


def load_file(path):
    with open(path) as f:
        doc = json.load(f)
    return doc.get("skip", DEFAULT_SKIP), doc.get("values", {})


def differing(domain, path):
    """Keys whose value in FILE differs from this machine's (compared as JSON,
    so a reformatted theme blob is not a difference)."""
    _, values = load_file(path)
    current = read_domain(domain)
    return [k for k, v in values.items()
            if k not in current or to_json(current[k]) != v]


def capture(domain, path):
    skip = DEFAULT_SKIP
    old_values = {}
    if os.path.exists(path):
        skip, old_values = load_file(path)
    current = read_domain(domain)
    values = {k: to_json(v) for k, v in sorted(current.items())
              if not skipped(k, skip)}
    with open(path, "w") as f:
        json.dump({"skip": skip, "values": values}, f, indent=2, sort_keys=False)
        f.write("\n")
    added = sorted(set(values) - set(old_values))
    removed = sorted(set(old_values) - set(values))
    changed = sorted(k for k in set(values) & set(old_values)
                     if values[k] != old_values[k])
    for label, keys in (("added", added), ("changed", changed), ("removed", removed)):
        for k in keys:
            print(f"{label}: {k}")
    if not (added or changed or removed):
        print("no changes")


def apply(domain, path):
    _, values = load_file(path)
    keys = differing(domain, path)
    if not keys:
        return
    # Merge into the whole domain and import it: `defaults write` can't express
    # nested values, and import replaces the domain, so start from what's there.
    current = read_domain(domain)
    for k in keys:
        current[k] = from_json(values[k])
    with tempfile.NamedTemporaryFile(suffix=".plist", delete=False) as f:
        plistlib.dump(current, f, fmt=plistlib.FMT_BINARY)
        tmp = f.name
    try:
        subprocess.run(["defaults", "import", domain, tmp], check=True)
    finally:
        os.unlink(tmp)
    for k in keys:
        print(k)


def main(argv):
    if len(argv) != 4 or argv[1] not in ("capture", "apply", "diff"):
        sys.exit(__doc__.split("\n\n")[1])
    cmd, domain, path = argv[1:]
    if cmd == "capture":
        capture(domain, path)
    elif cmd == "apply":
        apply(domain, path)
    else:
        keys = differing(domain, path)
        for k in keys:
            print(k)
        sys.exit(1 if keys else 0)


if __name__ == "__main__":
    try:
        main(sys.argv)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"Preferences error: {error}", file=sys.stderr)
        sys.exit(2)

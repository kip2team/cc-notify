#!/usr/bin/env python3
import json
import os
import subprocess
import sys


STATE_PATH = os.path.expanduser("~/.codex/cc-notify/state.json")
FAILURE_KEYS = {
    "exit_code",
    "exitCode",
    "return_code",
    "returnCode",
    "status_code",
    "statusCode",
}


def is_failure(value):
    if isinstance(value, dict):
        for key, item in value.items():
            if key in ("is_error", "isError", "error") and item:
                return True
            if key in FAILURE_KEYS:
                try:
                    return int(item) != 0
                except (TypeError, ValueError):
                    pass
            if key == "status" and isinstance(item, str):
                if item.lower() in {"error", "failed", "failure", "cancelled", "timeout"}:
                    return True
            if is_failure(item):
                return True
    elif isinstance(value, list):
        return any(is_failure(item) for item in value)
    return False


def open_hammerspoon(event):
    subprocess.run(
        ["open", "-g", f"hammerspoon://{event}"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )


def read_state():
    try:
        with open(STATE_PATH) as f:
            return json.load(f)
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def write_state(state):
    os.makedirs(os.path.dirname(STATE_PATH), exist_ok=True)
    with open(STATE_PATH, "w") as f:
        json.dump(state, f)


def clear_state():
    try:
        os.remove(STATE_PATH)
    except FileNotFoundError:
        pass


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""

    if mode == "clear":
        clear_state()
        open_hammerspoon("cc-notify-clear")
        return 0

    if mode == "stop":
        state = read_state()
        clear_state()
        if state.get("had_error"):
            open_hammerspoon("cc-notify-codex-error")
        else:
            open_hammerspoon("cc-notify-codex-done")
        return 0

    if mode != "post-tool-use":
        return 0

    try:
        payload = json.load(sys.stdin)
    except json.JSONDecodeError:
        return 0

    if is_failure(payload):
        write_state({"had_error": True})
        open_hammerspoon("cc-notify-codex-error")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

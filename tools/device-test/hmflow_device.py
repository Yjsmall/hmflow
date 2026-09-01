#!/usr/bin/env python3
"""Reusable HDC test helper for the HmFlow demo application."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import time
from datetime import datetime
from pathlib import Path
from typing import Any, Iterator

from PIL import Image


SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_DIR = SCRIPT_DIR.parent.parent
ARTIFACT_DIR = PROJECT_DIR / ".device-test"
BUNDLE = "com.yu.hmflow"
ABILITY = "EntryAbility"
DEFAULT_HAP = (
    PROJECT_DIR
    / "entry/build/default/outputs/default/entry-default-signed.hap"
)
BOUNDS_PATTERN = re.compile(
    r"^\[(?P<x1>\d+),(?P<y1>\d+)\]\[(?P<x2>\d+),(?P<y2>\d+)\]$"
)


def run(
    args: list[str],
    *,
    check: bool = True,
    capture_output: bool = True,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        args,
        check=check,
        text=True,
        errors="replace",
        capture_output=capture_output,
    )


def hdc(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return run(["hdc", *args], check=check)


def require_tools() -> None:
    if shutil.which("hdc") is None:
        raise SystemExit("hdc is not on PATH")


def connected_targets() -> list[str]:
    result = hdc("list", "targets", "-v")
    targets: list[str] = []
    for line in result.stdout.splitlines():
        if line.strip() and "Connected" in line:
            targets.append(line.split()[0])
    return targets


def require_device() -> str:
    targets = connected_targets()
    if not targets:
        raise SystemExit("No connected HarmonyOS device")
    if len(targets) > 1:
        raise SystemExit(f"More than one device is connected: {targets}")
    return targets[0]


def deploy(hap: Path, restart: bool = True) -> None:
    if not hap.is_file():
        raise SystemExit(f"HAP does not exist: {hap}")
    print(hdc("install", "-r", str(hap)).stdout.strip())
    if restart:
        start(restart=True)


def start(restart: bool = False) -> None:
    if restart:
        hdc("shell", "aa", "force-stop", BUNDLE, check=False)
    result = hdc("shell", "aa", "start", "-a", ABILITY, "-b", BUNDLE)
    print(result.stdout.strip())
    time.sleep(1.5)


def timestamped_dir(name: str | None = None) -> Path:
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    output = ARTIFACT_DIR / (name or stamp)
    output.mkdir(parents=True, exist_ok=True)
    return output


def capture(name: str | None = None) -> Path:
    output = timestamped_dir(name)
    remote_png = "/data/local/tmp/hmflow-screen.png"
    remote_layout = "/data/local/tmp/hmflow-layout.json"
    hdc("shell", "uitest", "screenCap", "-p", remote_png)
    hdc(
        "shell",
        "uitest",
        "dumpLayout",
        "-p",
        remote_layout,
        "-b",
        BUNDLE,
    )
    hdc("file", "recv", remote_png, str(output / "screen.png"))
    hdc("file", "recv", remote_layout, str(output / "layout.json"))

    logs = hdc("shell", "hilog", "-x", check=False).stdout
    app_logs = "\n".join(
        line for line in logs.splitlines() if BUNDLE in line
    )
    (output / "hilog.txt").write_text(app_logs + "\n", encoding="utf-8")

    with Image.open(output / "screen.png") as image:
        metadata = {
            "target": require_device(),
            "bundle": BUNDLE,
            "capturedAt": datetime.now().isoformat(timespec="seconds"),
            "screen": {"width": image.width, "height": image.height},
        }
        preview = image.copy()
        preview.thumbnail((1400, 1400))
        preview.save(output / "preview.png")
    (output / "metadata.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(output)
    return output


def walk(value: Any) -> Iterator[dict[str, Any]]:
    if isinstance(value, dict):
        yield value
        for child in value.values():
            yield from walk(child)
    elif isinstance(value, list):
        for child in value:
            yield from walk(child)


def dump_layout() -> dict[str, Any]:
    remote = "/data/local/tmp/hmflow-live-layout.json"
    local = ARTIFACT_DIR / "live-layout.json"
    ARTIFACT_DIR.mkdir(parents=True, exist_ok=True)
    hdc("shell", "uitest", "dumpLayout", "-p", remote, "-b", BUNDLE)
    hdc("file", "recv", remote, str(local))
    return json.loads(local.read_text(encoding="utf-8"))


def parse_bounds(raw: str) -> tuple[int, int, int, int]:
    match = BOUNDS_PATTERN.match(raw)
    if match is None:
        raise ValueError(f"Unsupported bounds value: {raw}")
    return tuple(int(match.group(key)) for key in ("x1", "y1", "x2", "y2"))


def node_with_text(text: str) -> dict[str, Any]:
    matches = [node for node in walk(dump_layout()) if node.get("text") == text]
    if not matches:
        raise SystemExit(f"No visible UI node has text {text!r}")
    # ArkUI commonly exposes both a clickable container and its inner Text
    # with the same aggregated text. Prefer the actionable container so node
    # drag/tap commands work without requiring implementation-specific types.
    actionable = [
        node
        for node in matches
        if node.get("clickable") == "true" and node.get("enabled") != "false"
    ]
    if len(actionable) == 1:
        return actionable[0]
    if len(matches) > 1:
        raise SystemExit(f"More than one UI node has text {text!r}")
    return matches[0]


def tap_text(text: str) -> None:
    node = node_with_text(text)
    x1, y1, x2, y2 = parse_bounds(node["bounds"])
    result = hdc(
        "shell",
        "uitest",
        "uiInput",
        "click",
        str((x1 + x2) // 2),
        str((y1 + y2) // 2),
    )
    print(result.stdout.strip())


def drag_text(text: str, dx: int, dy: int, velocity: int) -> None:
    node = node_with_text(text)
    x1, y1, x2, y2 = parse_bounds(node["bounds"])
    x = (x1 + x2) // 2
    y = (y1 + y2) // 2
    result = hdc(
        "shell",
        "uitest",
        "uiInput",
        "drag",
        str(x),
        str(y),
        str(x + dx),
        str(y + dy),
        str(velocity),
    )
    print(result.stdout.strip())


def print_nodes() -> None:
    keys = ("type", "text", "bounds", "clickable", "enabled")
    for node in walk(dump_layout()):
        if node.get("text"):
            print(
                json.dumps(
                    {key: node.get(key) for key in keys},
                    ensure_ascii=False,
                )
            )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    subparsers.add_parser("status")

    deploy_parser = subparsers.add_parser("deploy")
    deploy_parser.add_argument("--hap", type=Path, default=DEFAULT_HAP)
    deploy_parser.add_argument("--no-restart", action="store_true")

    start_parser = subparsers.add_parser("start")
    start_parser.add_argument("--restart", action="store_true")

    capture_parser = subparsers.add_parser("capture")
    capture_parser.add_argument("--name")

    tap_parser = subparsers.add_parser("tap")
    tap_parser.add_argument("text")

    drag_parser = subparsers.add_parser("drag")
    drag_parser.add_argument("text")
    drag_parser.add_argument("dx", type=int)
    drag_parser.add_argument("dy", type=int)
    drag_parser.add_argument("--velocity", type=int, default=600)

    subparsers.add_parser("nodes")
    args = parser.parse_args()

    require_tools()
    target = require_device()
    if args.command == "status":
        print(target)
    elif args.command == "deploy":
        deploy(args.hap.resolve(), restart=not args.no_restart)
    elif args.command == "start":
        start(restart=args.restart)
    elif args.command == "capture":
        capture(args.name)
    elif args.command == "tap":
        tap_text(args.text)
    elif args.command == "drag":
        drag_text(args.text, args.dx, args.dy, args.velocity)
    elif args.command == "nodes":
        print_nodes()


if __name__ == "__main__":
    main()

"""Shared helpers for the hmflow device parity scenarios.

Every scenario restarts the demo for a clean state, drives real touch input
through `uitest`, then asserts on the uitest layout tree (bounds are physical
pixels) and saves screenshots under `.device-test/` for the visual record.
"""
from __future__ import annotations

import re
import time
from pathlib import Path

import hmflow_device as dev


class ParityError(AssertionError):
    pass


def expect(condition: bool, message: str) -> None:
    if not condition:
        raise ParityError(message)


def fresh_start() -> None:
    """Force-stop and relaunch the demo so every scenario starts clean."""
    dev.start(restart=True)
    time.sleep(1.0)


def layout_nodes() -> list[dict]:
    return [n for n in dev.walk(dev.dump_layout()) if n.get("text") and n.get("bounds")]


def find_bounds(text: str, *, prefix: bool = False) -> tuple[tuple[int, int, int, int], dict]:
    """Bounds + node for the first UI node matching `text` (exact or prefix)."""
    matches = []
    for node in dev.walk(dev.dump_layout()):
        value = node.get("text")
        if not value or not node.get("bounds"):
            continue
        if (prefix and value.startswith(text)) or (not prefix and value == text):
            matches.append(node)
    expect(len(matches) >= 1, f"no UI node with text {text!r}")
    actionable = [n for n in matches if n.get("clickable") == "true"]
    chosen = actionable[0] if actionable else matches[0]
    return dev.parse_bounds(chosen["bounds"]), chosen


def center(bounds: tuple[int, int, int, int]) -> tuple[int, int]:
    x1, y1, x2, y2 = bounds
    return (x1 + x2) // 2, (y1 + y2) // 2


def tap_text_prefix(text: str) -> None:
    bounds, _ = find_bounds(text, prefix=True)
    x, y = center(bounds)
    dev.hdc("shell", "uitest", "uiInput", "click", str(x), str(y))


def tap_xy(x: int, y: int) -> None:
    dev.hdc("shell", "uitest", "uiInput", "click", str(x), str(y))


def double_tap_xy(x: int, y: int) -> None:
    dev.hdc("shell", "uitest", "uiInput", "doubleClick", str(x), str(y), "120")


def drag_xy(x1: int, y1: int, x2: int, y2: int, velocity: int = 600) -> None:
    dev.hdc(
        "shell", "uitest", "uiInput", "drag",
        str(x1), str(y1), str(x2), str(y2), str(velocity),
    )


def capture(name: str) -> Path:
    """Screenshot + layout + log snapshot under .device-test/<name>/."""
    return dev.capture(name=name)


def screen_bounds() -> tuple[int, int, int, int]:
    """Bounds of the display, taken from the layout dump root."""
    dump = dev.dump_layout()
    attributes = dump.get("attributes", {})
    raw = attributes.get("bounds")
    if raw:
        return dev.parse_bounds(raw)
    raise ParityError("layout dump root has no bounds attribute")


def count_selection() -> int:
    """Value of the demo's `框选中(N)` label while select mode is on."""
    pattern = re.compile(r"^框选中\((\d+)\)$")
    for node in layout_nodes():
        match = pattern.match(node["text"])
        if match:
            return int(match.group(1))
    raise ParityError("selection count label 框选中(N) not found; select mode is off?")

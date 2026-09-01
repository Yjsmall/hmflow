#!/usr/bin/env python3
"""Parity: after panning the canvas away, fitView brings every node back.

React Flow reference: fitView computes getViewportForBounds over all node
bounds (respecting min/maxZoom) and applies it — every node ends up visible.

Note: this scenario pans the CANVAS (drag on empty pane) instead of dragging
a node off-screen. Dragging a node against the screen edge engages autoPan,
whose interaction with fitView re-render is a known open issue (TODO.md
§6.6) — that combination is intentionally out of scope here.
"""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import capture, drag_xy, expect, find_bounds, fresh_start, screen_bounds, tap_text_prefix

LABELS = ["Input", "Router", "Scheduler", "Worker", "Output", "Nested A"]


def visible_within(bounds: tuple[int, int, int, int], frame: tuple[int, int, int, int], margin: int = 2) -> bool:
    return (
        bounds[0] >= frame[0] - margin
        and bounds[1] >= frame[1] - margin
        and bounds[2] <= frame[2] + margin
        and bounds[3] <= frame[3] + margin
    )


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    # pan the canvas twice so part of the content leaves the viewport
    drag_xy(2000, 300, 1200, 900, velocity=300)
    time.sleep(0.8)
    drag_xy(2000, 300, 1200, 900, velocity=300)
    time.sleep(0.8)
    capture(name="parity-fitview-before")

    tap_text_prefix("适")
    time.sleep(1.5)

    frame = screen_bounds()
    offscreen = []
    for label in LABELS:
        bounds, _ = find_bounds(label)
        if not visible_within(bounds, frame):
            offscreen.append((label, bounds))
    expect(not offscreen, f"fitView left nodes outside the viewport: {offscreen!r}")

    capture(name="parity-fitview-after")
    print("PASS fit-view: all demo nodes are back inside the viewport")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Parity: fitView remains correct after node-drag auto-pan.

React Flow reference: fitView computes getViewportForBounds over all node
bounds (respecting min/maxZoom) and applies it — every node ends up visible.

The node is deliberately dragged against the screen edge so autoPan and the
subsequent fitView render-state synchronization are both exercised.
"""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import capture, center, drag_xy, expect, find_bounds, fresh_start, screen_bounds, tap_text_prefix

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

    output_before, _ = find_bounds("Output")
    frame = screen_bounds()
    start_x, start_y = center(output_before)
    end_x = frame[2] - 36
    end_y = min(frame[3] - 160, start_y + 420)
    drag_xy(start_x, start_y, end_x, end_y, velocity=220)
    time.sleep(1.0)
    output_after, _ = find_bounds("Output")
    expect(
        center(output_after)[0] > start_x + 80,
        f"edge drag did not move Output far enough: {output_before} -> {output_after}",
    )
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
    print("PASS auto-pan + fit-view: dragged node and all demo nodes are visible")


if __name__ == "__main__":
    main()

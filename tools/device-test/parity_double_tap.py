#!/usr/bin/env python3
"""Parity: a double tap on empty pane zooms around the pointer."""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import double_tap_xy, expect, find_bounds, fresh_start, screen_bounds


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    before, _ = find_bounds("Input")
    frame = screen_bounds()
    # Top-right is empty in the demo and stays clear of Controls/MiniMap.
    double_tap_xy(frame[2] - 100, frame[1] + 120)
    time.sleep(0.8)
    after, _ = find_bounds("Input")

    before_width = before[2] - before[0]
    after_width = after[2] - after[0]
    expect(
        after_width > before_width * 1.1,
        f"double tap should zoom in: Input width {before_width} -> {after_width}",
    )
    dev.capture(name="parity-double-tap")
    print(f"PASS double-tap zoom: Input width {before_width} -> {after_width}")


if __name__ == "__main__":
    main()

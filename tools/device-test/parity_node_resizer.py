#!/usr/bin/env python3
"""Parity: the bottom-right NodeResizer control increases node dimensions."""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import drag_xy, expect, find_bounds, fresh_start, tap_xy


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    before, _ = find_bounds("Input")
    tap_xy((before[0] + before[2]) // 2, (before[1] + before[3]) // 2)
    time.sleep(0.4)
    # Selected nodes expose the bottom-right resize handle at their corner.
    drag_xy(before[2], before[3], before[2] + 140, before[3] + 90, velocity=220)
    time.sleep(0.8)
    after, _ = find_bounds("Input")

    before_size = (before[2] - before[0], before[3] - before[1])
    after_size = (after[2] - after[0], after[3] - after[1])
    expect(after_size[0] > before_size[0] + 40, f"node width did not grow: {before_size} -> {after_size}")
    expect(after_size[1] > before_size[1] + 20, f"node height did not grow: {before_size} -> {after_size}")
    dev.capture(name="parity-node-resizer")
    print(f"PASS node-resizer: {before_size} -> {after_size}")


if __name__ == "__main__":
    main()

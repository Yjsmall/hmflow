#!/usr/bin/env python3
"""Parity: dragging a node moves exactly that node and nothing else.

React Flow reference: node drag updates the dragged node's position only;
sibling nodes stay put (XYDrag). Runs against the real demo on the device.
"""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import center, expect, find_bounds, fresh_start, capture

DX = 180
DY = 120
# uiInput drag eases out near the end of the gesture, so the node lands a bit
# short of the raw pointer delta; plus snapToGrid (20 flow units) quantization.
TOLERANCE = 60


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    input_before, _ = find_bounds("Input")
    router_before, _ = find_bounds("Router")

    dev.drag_text("Input", DX, DY, velocity=300)
    time.sleep(0.8)

    input_after, _ = find_bounds("Input")
    router_after, _ = find_bounds("Router")

    dx = center(input_after)[0] - center(input_before)[0]
    dy = center(input_after)[1] - center(input_before)[1]
    expect(abs(dx - DX) <= TOLERANCE, f"Input x moved {dx}, expected {DX}±{TOLERANCE}")
    expect(abs(dy - DY) <= TOLERANCE, f"Input y moved {dy}, expected {DY}±{TOLERANCE}")

    rdx = center(router_after)[0] - center(router_before)[0]
    rdy = center(router_after)[1] - center(router_before)[1]
    expect(abs(rdx) <= 5 and abs(rdy) <= 5, f"Router must not move, moved ({rdx}, {rdy})")

    capture(name="parity-node-drag")
    print(f"PASS node-drag: Input moved ({dx}, {dy}) ≈ ({DX}, {DY}); Router stayed put")


if __name__ == "__main__":
    main()

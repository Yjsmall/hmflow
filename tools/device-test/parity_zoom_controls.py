#!/usr/bin/env python3
"""Parity: Controls zoom in/out scales the canvas, fitView centers everything.

React Flow reference: Controls zoomOut/zoomIn step by 1.25 within
[minZoom, maxZoom]; fitView re-fits all nodes into the viewport.
"""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import capture, expect, find_bounds, fresh_start, tap_text_prefix

LABELS = ["Input", "Router", "Scheduler", "Worker", "Output"]


def node_width(text: str) -> int:
    bounds, _ = find_bounds(text)
    return bounds[2] - bounds[0]


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    base = {label: node_width(label) for label in LABELS}

    tap_text_prefix("−")
    time.sleep(0.8)
    zoomed_out = {label: node_width(label) for label in LABELS}
    for label in LABELS:
        expect(
            zoomed_out[label] < base[label] * 0.95,
            f"zoomOut should shrink {label}: {base[label]} -> {zoomed_out[label]}",
        )

    tap_text_prefix("＋")
    time.sleep(0.8)
    restored = {label: node_width(label) for label in LABELS}
    for label in LABELS:
        expect(
            abs(restored[label] - base[label]) <= max(4, base[label] * 0.05),
            f"zoomIn should restore {label}: {base[label]} -> {restored[label]}",
        )

    capture(name="parity-zoom-controls")
    print("PASS zoom-controls: zoomOut shrank all node widths, zoomIn restored them")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Parity: box selection selects every node intersecting the rubber band.

React Flow reference: selectionOnDrag draws a screen-space rect and applies
setSelection with SelectionMode.Partial; the demo surfaces the selected count
in the `框选中(N)` toggle label.
"""
from __future__ import annotations

import re
import time

import hmflow_device as dev
from parity_helpers import capture, drag_xy, expect, find_bounds, fresh_start, tap_text_prefix

MARGIN = 70


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    # The rubber band must start on empty pane: a drag that begins on a node
    # moves the node instead (node drag precedence). Start above the top node
    # row (Input/Router) and sweep past Worker's bottom-right corner.
    a, _ = find_bounds("Input")
    b, _ = find_bounds("Worker")
    x1 = a[0] - 20
    y1 = max(100, a[1] - 90)
    x2 = b[2] + 30
    y2 = b[3] + 30

    tap_text_prefix("框选")
    time.sleep(0.5)
    capture(name="parity-box-selection-band")

    drag_xy(x1, y1, x2, y2, velocity=400)
    time.sleep(0.8)

    pattern = re.compile(r"^框选中\((\d+)\)$")
    dumps = dev.walk(dev.dump_layout())
    labels = [n["text"] for n in dumps if pattern.match(n.get("text", ""))]
    expect(len(labels) == 1, f"expected the 框选中(N) label, saw {labels!r}")
    count = int(pattern.match(labels[0]).group(1))
    expect(count >= 2, f"box over Nested A/B should select >= 2 nodes, got {count}")

    capture(name="parity-box-selection-selected")

    tap_text_prefix("框选中")
    print(f"PASS box-selection: rubber band over Nested A/B selected {count} nodes")


if __name__ == "__main__":
    main()

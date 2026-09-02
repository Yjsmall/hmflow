#!/usr/bin/env python3
"""Parity: create an edge by handle drag, then reconnect its target endpoint."""
from __future__ import annotations

import time

import hmflow_device as dev
from parity_helpers import center, count_selection, drag_xy, expect, find_bounds, fresh_start, tap_text_prefix, tap_xy


def source_handle(bounds: tuple[int, int, int, int]) -> tuple[int, int]:
    return (bounds[0] + bounds[2]) // 2, bounds[3]


def target_handle(bounds: tuple[int, int, int, int]) -> tuple[int, int]:
    return (bounds[0] + bounds[2]) // 2, bounds[1]


def midpoint(a: tuple[int, int], b: tuple[int, int]) -> tuple[int, int]:
    return (a[0] + b[0]) // 2, (a[1] + b[1]) // 2


def main() -> None:
    dev.require_tools()
    dev.require_device()
    fresh_start()

    output, _ = find_bounds("Output")
    input_node, _ = find_bounds("Input")
    scheduler, _ = find_bounds("Scheduler")
    source = source_handle(output)
    first_target = target_handle(input_node)
    second_target = target_handle(scheduler)

    drag_xy(*source, *first_target, velocity=260)
    time.sleep(0.8)

    # Select the newly created path and expose the demo's selected element count.
    tap_xy(*midpoint(source, first_target))
    tap_text_prefix("框选")
    expect(count_selection() == 1, "new Output -> Input edge was not selectable")
    dev.capture(name="parity-connection-created")

    # A selected edge exposes endpoint controls at the handle positions.
    drag_xy(*first_target, *second_target, velocity=240)
    time.sleep(0.8)
    tap_xy(*midpoint(source, second_target))
    expect(count_selection() == 0, "reconnected Output -> Scheduler edge was not hit at its new path")
    dev.capture(name="parity-connection-reconnected")
    print("PASS connection/reconnect: Output -> Input -> Scheduler")


if __name__ == "__main__":
    main()

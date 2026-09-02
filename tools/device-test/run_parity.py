#!/usr/bin/env python3
"""Run every automated HmFlow device parity scenario in a clean process."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path


SCENARIOS = [
    "parity_node_drag.py",
    "parity_box_selection.py",
    "parity_zoom_controls.py",
    "parity_double_tap.py",
    "parity_connection_reconnect.py",
    "parity_node_resizer.py",
    "parity_fitview.py",
]


def main() -> None:
    directory = Path(__file__).resolve().parent
    for scenario in SCENARIOS:
        print(f"==> {scenario}", flush=True)
        subprocess.run([sys.executable, str(directory / scenario)], check=True)
    print(f"PASS {len(SCENARIOS)} device parity scenarios")


if __name__ == "__main__":
    main()

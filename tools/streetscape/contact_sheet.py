"""Publish the indexed street furniture collection from the Godot studio renders."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools"))
from architecture.contact_sheet import make_sheet


if __name__ == "__main__":
    make_sheet(ROOT / "assets/streetscape", ROOT / ".godot/streetscape-preview/forward_plus",
               ROOT / "previews/luma-streetscape.jpg", "Городское благоустройство", {})

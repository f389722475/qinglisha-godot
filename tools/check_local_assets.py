"""Check source-side names needed by the offline front-end; no extraction."""
from pathlib import Path
import argparse

ANCHORS = (
    "original_pc/front/lobby/t186-hall.jpg",
    "original_pc/front_welcome",
    "original_pc/board_surface/table_19_1.jpg",
    "original_pc/demo_integration/badges.json",
    "original_pc/demo_integration/welcome-186.ogg",
    "original_pc/demo_integration/skin_dynamic_frame4.png",
    "original_pc/demo_integration/skin_dynamic_frame5.png",
    "original_pc/demo_integration/skin_dynamic_frame6.png",
    "original_pc/spine36/cuifu/mask.png",
    "original_pc/spine36/pc_spine36.gdextension",
    "original_pc/spine36/qingli_spine36_events_064.dll",
    "original_pc/static_skin_switch/fire.tscn",
    "original_pc/qingli/skins.json",
    "original_pc/qingli/motion_packs",
    "original_pc/hero_voices",
)

def missing(root):
    return [f for f in ANCHORS if not (root / f).exists()]

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", type=Path,
                        default=Path(__file__).resolve().parents[1] / "game/assets/local")
    args = parser.parse_args()
    errors = missing(args.root)
    if errors:
        for f in errors:
            print("Missing:", f)
        raise SystemExit(1)
    print(f"{len(ANCHORS)} media anchors found; this is not a full content audit.")

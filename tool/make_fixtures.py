#!/usr/bin/env python3
"""Generate the PPTX golden fixture corpus.

Every fixture is authored here rather than downloaded, so the corpus has a
single auditable provenance: this script plus the pinned python-pptx in
tool/requirements.txt. Regenerating produces byte-identical archives, which is
what lets tool/ci.sh treat a fixture diff as a real regression.

Usage:
    python3 tool/make_fixtures.py [--output DIR] [--list] [--only NAME ...]
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fixtures import chart_smartart_decks as charts  # noqa: E402
from fixtures import deck_decks as decks  # noqa: E402
from fixtures import shape_decks as shapes  # noqa: E402
from fixtures import table_image_decks as tables  # noqa: E402
from fixtures import text_decks as texts  # noqa: E402

DEFAULT_OUTPUT = SCRIPT_DIR.parent / "test" / "fixtures" / "pptx"


def _asset_dir(output_dir: Path) -> Path:
    return output_dir / ".assets"


def build_registry(output_dir: Path) -> dict[str, callable]:
    assets = _asset_dir(output_dir)
    return {
        "text-basic": texts.build_text_basic,
        "text-rich-runs": texts.build_text_rich_runs,
        "text-multiline": texts.build_text_multiline,
        "text-autofit": texts.build_text_autofit,
        "text-vertical-anchor": texts.build_text_vertical_anchor,
        "bullets-multilevel": texts.build_bullets_multilevel,
        "bullets-autonum": texts.build_bullets_autonum,
        "shapes-presets": shapes.build_shapes_presets,
        "shapes-rotated": shapes.build_shapes_rotated,
        "freeform": shapes.build_freeform,
        "gradients-effects": shapes.build_gradients_effects,
        "pattern-fill": shapes.build_pattern_fill,
        "grouped-shapes": shapes.build_grouped_shapes,
        "lines-connectors": shapes.build_lines_connectors,
        "table-merges": tables.build_table_merges,
        "table-styled": tables.build_table_styled,
        "table-column-widths": tables.build_table_column_widths,
        "images-crops": lambda path: tables.build_images_crops(path, assets),
        "images-aspect": lambda path: tables.build_images_aspect(path, assets),
        "images-large": lambda path: tables.build_images_large(path, assets),
        "charts-basic": charts.build_charts_basic,
        "charts-pie": charts.build_charts_pie,
        "charts-line": charts.build_charts_line,
        "charts-area-scatter": charts.build_charts_area_scatter,
        "smartart-process": charts.build_smartart_process,
        "smartart-cycle": charts.build_smartart_cycle,
        "smartart-hierarchy": charts.build_smartart_hierarchy,
        "masters-placeholders": decks.build_masters_placeholders,
        "themes-custom": decks.build_themes_custom,
        "anims-sequence": decks.build_anims_sequence,
        "transitions-notes-links": decks.build_transitions_notes_links,
        "headers-footers": decks.build_headers_footers,
        "deck-43": decks.build_deck_43,
        "deck-multislide": decks.build_multislide_deck,
    }


def generate(output_dir: Path, only: list[str] | None) -> list[tuple[str, str]]:
    registry = build_registry(output_dir)
    selected = sorted(registry) if not only else sorted(only)

    unknown = [name for name in selected if name not in registry]
    if unknown:
        raise SystemExit("unknown fixture names: " + ", ".join(unknown))

    output_dir.mkdir(parents=True, exist_ok=True)
    results = []
    for name in selected:
        destination = output_dir / (name + ".pptx")
        registry[name](destination)
        digest = hashlib.sha256(destination.read_bytes()).hexdigest()
        results.append((name, digest))

    assets = _asset_dir(output_dir)
    if assets.exists():
        shutil.rmtree(assets)

    return results


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate deterministic PPTX fixtures."
    )
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--list", action="store_true", help="print fixture names and exit"
    )
    parser.add_argument(
        "--only", nargs="+", metavar="NAME", help="generate a subset"
    )
    arguments = parser.parse_args()

    if arguments.list:
        for name in sorted(build_registry(arguments.output)):
            print(name)
        return 0

    results = generate(arguments.output.resolve(), arguments.only)
    for name, digest in results:
        print(digest[:16] + "  " + name + ".pptx")
    print(str(len(results)) + " fixtures written to " + str(arguments.output))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

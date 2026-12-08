"""Shared helpers for deterministic PPTX fixture generation.

Determinism matters because `tool/ci.sh` asserts that regenerating the corpus
produces byte-identical archives; a drifting fixture would turn every golden
comparison into a false failure. python-pptx stamps both the core properties
and the zip entry headers with wall-clock time, so both are overwritten here.
"""

from __future__ import annotations

import io
import re
import zipfile
from datetime import datetime
from pathlib import Path

from pptx import Presentation
from pptx.util import Emu

FIXED_TIMESTAMP = datetime(2026, 1, 1, 0, 0, 0)
FIXED_TIMESTAMP_TEXT = b"2026-01-01T00:00:00Z"
FIXED_ZIP_DATE = (1980, 1, 1, 0, 0, 0)
FIXED_AUTHOR = "slide-fixture-generator"

CORE_TIMESTAMP_PATTERN = re.compile(
    rb"(<dcterms:(?:created|modified)[^>]*>)([^<]*)(</dcterms:(?:created|modified)>)"
)

SLIDE_WIDTH_16_9 = Emu(12192000)
SLIDE_HEIGHT_16_9 = Emu(6858000)
SLIDE_WIDTH_4_3 = Emu(9144000)
SLIDE_HEIGHT_4_3 = Emu(6858000)

BLANK_LAYOUT_INDEX = 6
TITLE_ONLY_LAYOUT_INDEX = 5
TITLE_CONTENT_LAYOUT_INDEX = 1
TITLE_SLIDE_LAYOUT_INDEX = 0


def new_presentation(widescreen: bool = True) -> Presentation:
    """Empty deck with a pinned slide size and reproducible core properties."""
    presentation = Presentation()
    if widescreen:
        presentation.slide_width = SLIDE_WIDTH_16_9
        presentation.slide_height = SLIDE_HEIGHT_16_9
    else:
        presentation.slide_width = SLIDE_WIDTH_4_3
        presentation.slide_height = SLIDE_HEIGHT_4_3
    _pin_core_properties(presentation)
    return presentation


def _pin_core_properties(presentation: Presentation) -> None:
    properties = presentation.core_properties
    properties.author = FIXED_AUTHOR
    properties.last_modified_by = FIXED_AUTHOR
    properties.created = FIXED_TIMESTAMP
    properties.modified = FIXED_TIMESTAMP
    properties.revision = 1
    properties.title = ""
    properties.subject = ""
    properties.comments = ""


def add_blank_slide(presentation: Presentation):
    return presentation.slides.add_slide(
        presentation.slide_layouts[BLANK_LAYOUT_INDEX]
    )


def add_layout_slide(presentation: Presentation, layout_index: int):
    return presentation.slides.add_slide(presentation.slide_layouts[layout_index])


def save_normalized(presentation: Presentation, destination: Path) -> None:
    """Write the deck, then rewrite the archive with pinned entry metadata."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    staging_path = destination.with_suffix(".pptx.staging")
    presentation.save(str(staging_path))
    _rewrite_archive_deterministically(staging_path, destination)
    staging_path.unlink()


def _rewrite_archive_deterministically(source: Path, destination: Path) -> None:
    with zipfile.ZipFile(source, "r") as source_archive:
        entries = sorted(source_archive.namelist())
        payloads = {name: source_archive.read(name) for name in entries}

    for name in entries:
        if name.endswith(".xlsx"):
            payloads[name] = _normalize_nested_archive(payloads[name])

    with zipfile.ZipFile(
        destination, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
    ) as destination_archive:
        for name in entries:
            info = zipfile.ZipInfo(filename=name, date_time=FIXED_ZIP_DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o600 << 16
            info.create_system = 0
            destination_archive.writestr(info, payloads[name])


def _normalize_nested_archive(blob: bytes) -> bytes:
    """Pin entry metadata and core properties inside an embedded archive.

    Chart parts embed a whole xlsx workbook. Two things in it move on every
    run: the zip entry timestamps, and the wall-clock `dcterms:created` and
    `dcterms:modified` values in its own `docProps/core.xml`. Both are pinned
    so the outer .pptx hash is stable.
    """
    with zipfile.ZipFile(io.BytesIO(blob), "r") as nested:
        entries = sorted(nested.namelist())
        payloads = {name: nested.read(name) for name in entries}

    if "docProps/core.xml" in payloads:
        payloads["docProps/core.xml"] = _pin_core_xml_timestamps(
            payloads["docProps/core.xml"]
        )

    buffer = io.BytesIO()
    with zipfile.ZipFile(
        buffer, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6
    ) as rebuilt:
        for name in entries:
            info = zipfile.ZipInfo(filename=name, date_time=FIXED_ZIP_DATE)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o600 << 16
            info.create_system = 0
            rebuilt.writestr(info, payloads[name])
    return buffer.getvalue()


def _pin_core_xml_timestamps(core_xml: bytes) -> bytes:
    return CORE_TIMESTAMP_PATTERN.sub(
        lambda match: match.group(1) + FIXED_TIMESTAMP_TEXT + match.group(3),
        core_xml,
    )

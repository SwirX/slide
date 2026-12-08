"""Table and image fixtures."""

from __future__ import annotations

from pathlib import Path

from pptx.dml.color import RGBColor
from pptx.util import Emu, Pt

from .common import add_blank_slide, new_presentation, save_normalized
from .raster import write_checker_png, write_solid_png

DRAWINGML_NS = "{http://schemas.openxmlformats.org/drawingml/2006/main}"


def build_table_merges(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    graphic_frame = slide.shapes.add_table(
        4, 4, Emu(914400), Emu(914400), Emu(9144000), Emu(3200400)
    )
    table = graphic_frame.table

    for column_index in range(4):
        table.cell(0, column_index).text = "H" + str(column_index)

    for row_index in range(1, 4):
        for column_index in range(4):
            table.cell(row_index, column_index).text = (
                "r" + str(row_index) + "c" + str(column_index)
            )

    table.cell(1, 0).merge(table.cell(1, 1))
    table.cell(2, 2).merge(table.cell(3, 2))

    save_normalized(presentation, destination)


def build_table_styled(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    graphic_frame = slide.shapes.add_table(
        3, 3, Emu(914400), Emu(914400), Emu(7315200), Emu(2743200)
    )
    table = graphic_frame.table
    table.first_row = True
    table.horz_banding = True

    palette = [
        RGBColor(0x1E, 0x88, 0xE5),
        RGBColor(0xE3, 0xF2, 0xFD),
        RGBColor(0xFF, 0xFF, 0xFF),
    ]

    for row_index in range(3):
        for column_index in range(3):
            cell = table.cell(row_index, column_index)
            cell.text = "cell " + str(row_index) + str(column_index)
            cell.fill.solid()
            cell.fill.fore_color.rgb = palette[row_index]
            cell.text_frame.paragraphs[0].runs[0].font.size = Pt(14)
            _apply_cell_borders(cell, color="424242", width_emu=12700)

    save_normalized(presentation, destination)


def build_table_column_widths(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    graphic_frame = slide.shapes.add_table(
        2, 3, Emu(914400), Emu(914400), Emu(8229600), Emu(1828800)
    )
    table = graphic_frame.table
    widths = [Emu(1371600), Emu(2743200), Emu(4114800)]
    for column, width in zip(table.columns, widths):
        column.width = width
    table.rows[0].height = Emu(685800)
    table.rows[1].height = Emu(1143000)
    for row_index in range(2):
        for column_index in range(3):
            table.cell(row_index, column_index).text = (
                str(row_index) + "," + str(column_index)
            )
    save_normalized(presentation, destination)


def build_images_crops(destination: Path, asset_dir: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    checker = write_checker_png(
        asset_dir / "checker.png", 256, 256, (0x21, 0x21, 0x21), (0xEE, 0xEE, 0xEE)
    )

    uncropped = slide.shapes.add_picture(
        str(checker), Emu(914400), Emu(914400), Emu(3200400), Emu(3200400)
    )
    del uncropped

    cropped = slide.shapes.add_picture(
        str(checker), Emu(5029200), Emu(914400), Emu(3200400), Emu(3200400)
    )
    cropped.crop_left = 0.25
    cropped.crop_top = 0.10
    cropped.crop_right = 0.15
    cropped.crop_bottom = 0.20

    save_normalized(presentation, destination)


def build_images_aspect(destination: Path, asset_dir: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    wide = write_solid_png(asset_dir / "wide.png", 320, 80, (0x00, 0x96, 0x88))
    tall = write_solid_png(asset_dir / "tall.png", 80, 320, (0x9C, 0x27, 0xB0))

    slide.shapes.add_picture(
        str(wide), Emu(914400), Emu(914400), Emu(4572000), Emu(1143000)
    )
    slide.shapes.add_picture(
        str(tall), Emu(6096000), Emu(914400), Emu(1143000), Emu(4572000)
    )
    save_normalized(presentation, destination)


def build_images_large(destination: Path, asset_dir: Path) -> None:
    """Perf fixture: one large raster so decode-time resizing is measurable."""
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    large = write_checker_png(
        asset_dir / "large.png",
        1600,
        1200,
        (0x37, 0x47, 0x4F),
        (0xCF, 0xD8, 0xDC),
        cell=8,
    )
    slide.shapes.add_picture(
        str(large), Emu(0), Emu(0), Emu(12192000), Emu(6858000)
    )
    save_normalized(presentation, destination)


def _apply_cell_borders(cell, color: str, width_emu: int) -> None:
    """Insert `a:lnL/R/T/B`; python-pptx has no cell border writer."""
    cell_properties = cell._tc.get_or_add_tcPr()
    for tag in ("lnL", "lnR", "lnT", "lnB"):
        existing = cell_properties.find(DRAWINGML_NS + tag)
        if existing is not None:
            cell_properties.remove(existing)
        line = cell_properties.makeelement(
            DRAWINGML_NS + tag,
            {"w": str(width_emu), "cap": "flat", "cmpd": "sng", "algn": "ctr"},
        )
        fill = line.makeelement(DRAWINGML_NS + "solidFill", {})
        fill.append(fill.makeelement(DRAWINGML_NS + "srgbClr", {"val": color}))
        line.append(fill)
        line.append(
            line.makeelement(DRAWINGML_NS + "prstDash", {"val": "solid"})
        )
        cell_properties.append(line)

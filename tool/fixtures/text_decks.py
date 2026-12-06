"""Text, bullet and autofit fixtures."""

from __future__ import annotations

from pathlib import Path

from pptx.dml.color import RGBColor
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Emu, Pt

from .common import (
    TITLE_CONTENT_LAYOUT_INDEX,
    add_blank_slide,
    add_layout_slide,
    new_presentation,
    save_normalized,
)


def build_text_basic(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(914400), Emu(914400), Emu(6096000), Emu(1143000)
    )
    frame = box.text_frame
    frame.text = "Single styled paragraph"
    run = frame.paragraphs[0].runs[0]
    run.font.size = Pt(32)
    run.font.name = "Arial"
    save_normalized(presentation, destination)


def build_text_rich_runs(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(914400), Emu(914400), Emu(9144000), Emu(1600200)
    )
    paragraph = box.text_frame.paragraphs[0]

    plain = paragraph.add_run()
    plain.text = "plain "
    plain.font.size = Pt(24)

    bold = paragraph.add_run()
    bold.text = "bold "
    bold.font.size = Pt(24)
    bold.font.bold = True

    italic = paragraph.add_run()
    italic.text = "italic "
    italic.font.size = Pt(24)
    italic.font.italic = True

    underlined = paragraph.add_run()
    underlined.text = "underline "
    underlined.font.size = Pt(24)
    underlined.font.underline = True

    colored = paragraph.add_run()
    colored.text = "crimson"
    colored.font.size = Pt(28)
    colored.font.color.rgb = RGBColor(0xDC, 0x14, 0x3C)
    colored.font.name = "Georgia"

    save_normalized(presentation, destination)


def build_text_multiline(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(914400), Emu(685800), Emu(9144000), Emu(3429000)
    )
    frame = box.text_frame
    frame.word_wrap = True

    alignments = [
        ("left aligned paragraph", PP_ALIGN.LEFT),
        ("centered paragraph", PP_ALIGN.CENTER),
        ("right aligned paragraph", PP_ALIGN.RIGHT),
        ("justified paragraph with enough words to wrap", PP_ALIGN.JUSTIFY),
    ]

    frame.text = alignments[0][0]
    frame.paragraphs[0].alignment = alignments[0][1]
    frame.paragraphs[0].runs[0].font.size = Pt(20)

    for text, alignment in alignments[1:]:
        paragraph = frame.add_paragraph()
        paragraph.text = text
        paragraph.alignment = alignment
        paragraph.runs[0].font.size = Pt(20)
        paragraph.space_before = Pt(6)
        paragraph.space_after = Pt(6)

    save_normalized(presentation, destination)


def build_bullets_multilevel(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_layout_slide(presentation, TITLE_CONTENT_LAYOUT_INDEX)
    slide.shapes.title.text = "Four level outline"

    frame = slide.placeholders[1].text_frame
    frame.text = "Level zero"
    frame.paragraphs[0].level = 0

    for level, text in enumerate(
        ["Level one", "Level two", "Level three"], start=1
    ):
        paragraph = frame.add_paragraph()
        paragraph.text = text
        paragraph.level = level

    save_normalized(presentation, destination)


def build_bullets_autonum(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(914400), Emu(914400), Emu(7315200), Emu(3200400)
    )
    frame = box.text_frame
    frame.text = "First numbered item"

    for text in ["Second numbered item", "Third numbered item"]:
        paragraph = frame.add_paragraph()
        paragraph.text = text

    for paragraph in frame.paragraphs:
        _apply_auto_number(paragraph, scheme="arabicPeriod", start_at=1)

    save_normalized(presentation, destination)


def build_text_autofit(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(914400), Emu(914400), Emu(3657600), Emu(1143000)
    )
    frame = box.text_frame
    frame.word_wrap = True
    frame.text = (
        "A deliberately long sentence that overflows its box so PowerPoint "
        "records a normAutofit fontScale and lnSpcReduction pair."
    )
    frame.paragraphs[0].runs[0].font.size = Pt(28)
    _apply_norm_autofit(frame, font_scale=62500, line_spacing_reduction=20000)
    save_normalized(presentation, destination)


def build_text_vertical_anchor(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    anchors = [MSO_ANCHOR.TOP, MSO_ANCHOR.MIDDLE, MSO_ANCHOR.BOTTOM]
    for index, anchor in enumerate(anchors):
        box = slide.shapes.add_textbox(
            Emu(914400 + index * 3657600),
            Emu(914400),
            Emu(3200400),
            Emu(2286000),
        )
        frame = box.text_frame
        frame.vertical_anchor = anchor
        frame.text = anchor.__class__.__name__ + " " + str(index)
        frame.paragraphs[0].runs[0].font.size = Pt(18)
    save_normalized(presentation, destination)


def _apply_auto_number(paragraph, scheme: str, start_at: int) -> None:
    """Insert `a:buAutoNum`; python-pptx exposes no typed API for bullets."""
    properties = paragraph._pPr
    if properties is None:
        properties = paragraph._p.get_or_add_pPr()
    existing = properties.find(
        "{http://schemas.openxmlformats.org/drawingml/2006/main}buAutoNum"
    )
    if existing is not None:
        properties.remove(existing)
    element = properties.makeelement(
        "{http://schemas.openxmlformats.org/drawingml/2006/main}buAutoNum",
        {"type": scheme, "startAt": str(start_at)},
    )
    properties.append(element)


def _apply_norm_autofit(
    text_frame, font_scale: int, line_spacing_reduction: int
) -> None:
    """Insert `a:normAutofit` with explicit scale factors."""
    body_properties = text_frame._txBody.bodyPr
    for tag in ("noAutofit", "normAutofit", "spAutoFit"):
        existing = body_properties.find(
            "{http://schemas.openxmlformats.org/drawingml/2006/main}" + tag
        )
        if existing is not None:
            body_properties.remove(existing)
    element = body_properties.makeelement(
        "{http://schemas.openxmlformats.org/drawingml/2006/main}normAutofit",
        {
            "fontScale": str(font_scale),
            "lnSpcReduction": str(line_spacing_reduction),
        },
    )
    body_properties.append(element)

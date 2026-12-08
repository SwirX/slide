"""Deck-level fixtures: masters, themes, animations, transitions, notes, links."""

from __future__ import annotations

from pathlib import Path

from lxml import etree
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.util import Emu, Pt

from .common import (
    TITLE_CONTENT_LAYOUT_INDEX,
    TITLE_SLIDE_LAYOUT_INDEX,
    add_blank_slide,
    add_layout_slide,
    new_presentation,
    save_normalized,
)

DRAWINGML_NS = "{http://schemas.openxmlformats.org/drawingml/2006/main}"
PRESENTATION_NS = "{http://schemas.openxmlformats.org/presentationml/2006/main}"


def build_masters_placeholders(destination: Path) -> None:
    presentation = new_presentation()

    title_slide = add_layout_slide(presentation, TITLE_SLIDE_LAYOUT_INDEX)
    title_slide.shapes.title.text = "Deck title"
    title_slide.placeholders[1].text = "Deck subtitle"

    content_slide = add_layout_slide(presentation, TITLE_CONTENT_LAYOUT_INDEX)
    content_slide.shapes.title.text = "Content heading"
    body = content_slide.placeholders[1].text_frame
    body.text = "Body placeholder line one"
    second = body.add_paragraph()
    second.text = "Body placeholder line two"
    second.level = 1

    save_normalized(presentation, destination)


def build_themes_custom(destination: Path) -> None:
    presentation = new_presentation()
    _override_color_scheme(
        presentation,
        {
            "dk1": "101014",
            "lt1": "FAFAFA",
            "dk2": "1F1F27",
            "lt2": "ECEFF1",
            "accent1": "7C4DFF",
            "accent2": "00E5FF",
            "accent3": "FF4081",
            "accent4": "FFD740",
            "accent5": "69F0AE",
            "accent6": "FF6E40",
            "hlink": "40C4FF",
            "folHlink": "B388FF",
        },
    )
    slide = add_blank_slide(presentation)
    for index in range(6):
        shape = slide.shapes.add_shape(
            MSO_SHAPE.RECTANGLE,
            Emu(457200 + index * 1905000),
            Emu(2286000),
            Emu(1600200),
            Emu(1600200),
        )
        _apply_scheme_fill(shape, "accent" + str(index + 1))
    save_normalized(presentation, destination)


def build_anims_sequence(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    shape_ids = []
    for index in range(3):
        shape = slide.shapes.add_shape(
            MSO_SHAPE.RECTANGLE,
            Emu(914400 + index * 3200400),
            Emu(2286000),
            Emu(2286000),
            Emu(1371600),
        )
        shape.fill.solid()
        shape.fill.fore_color.rgb = RGBColor(0x21, 0x96, 0xF3)
        shape.text_frame.text = "Step " + str(index + 1)
        shape_ids.append(shape.shape_id)

    _append_entrance_sequence(slide, shape_ids)
    save_normalized(presentation, destination)


def build_transitions_notes_links(destination: Path) -> None:
    presentation = new_presentation()

    first = add_blank_slide(presentation)
    box = first.shapes.add_textbox(
        Emu(914400), Emu(1371600), Emu(7315200), Emu(1143000)
    )
    paragraph = box.text_frame.paragraphs[0]
    run = paragraph.add_run()
    run.text = "External link"
    run.font.size = Pt(24)
    run.hyperlink.address = "https://example.com/spec"
    first.notes_slide.notes_text_frame.text = (
        "Speaker notes for the first slide."
    )
    _append_transition(first, "fade", duration_ms=700)

    second = add_blank_slide(presentation)
    second_box = second.shapes.add_textbox(
        Emu(914400), Emu(1371600), Emu(7315200), Emu(1143000)
    )
    second_box.text_frame.text = "Second slide"
    second.notes_slide.notes_text_frame.text = "Notes on slide two."
    _append_transition(second, "push", duration_ms=500, direction="l")

    save_normalized(presentation, destination)


def build_headers_footers(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_layout_slide(presentation, TITLE_CONTENT_LAYOUT_INDEX)
    slide.shapes.title.text = "Slide with footer placeholders"
    slide.placeholders[1].text_frame.text = "Body content"
    _append_footer_placeholders(slide)
    save_normalized(presentation, destination)


def build_deck_43(destination: Path) -> None:
    presentation = new_presentation(widescreen=False)
    slide = add_blank_slide(presentation)
    box = slide.shapes.add_textbox(
        Emu(685800), Emu(685800), Emu(7772400), Emu(1143000)
    )
    box.text_frame.text = "Four by three deck"
    box.text_frame.paragraphs[0].runs[0].font.size = Pt(28)
    save_normalized(presentation, destination)


def build_multislide_deck(destination: Path, slide_count: int = 12) -> None:
    presentation = new_presentation()
    for index in range(slide_count):
        slide = add_blank_slide(presentation)
        box = slide.shapes.add_textbox(
            Emu(914400), Emu(914400), Emu(9144000), Emu(1143000)
        )
        box.text_frame.text = "Slide " + str(index + 1)
        box.text_frame.paragraphs[0].runs[0].font.size = Pt(30)
        marker = slide.shapes.add_shape(
            MSO_SHAPE.RECTANGLE,
            Emu(914400),
            Emu(2743200),
            Emu(1828800 + index * 152400),
            Emu(457200),
        )
        marker.fill.solid()
        marker.fill.fore_color.rgb = RGBColor(0x21, 0x96, 0xF3)
    save_normalized(presentation, destination)


def _override_color_scheme(presentation, slots: dict[str, str]) -> None:
    """Rewrite `a:clrScheme` slots directly in the theme part blob.

    The theme part is opaque to python-pptx (a plain `Part`, not an XML part),
    so the blob is parsed, edited and written back rather than reached through
    an element tree the library does not expose.
    """
    theme_part = presentation.slide_masters[0].part.part_related_by(
        "http://schemas.openxmlformats.org/officeDocument/2006/"
        "relationships/theme"
    )
    theme_root = etree.fromstring(theme_part.blob)
    scheme = theme_root.find(
        DRAWINGML_NS + "themeElements/" + DRAWINGML_NS + "clrScheme"
    )
    if scheme is None:
        return
    for slot, value in slots.items():
        slot_element = scheme.find(DRAWINGML_NS + slot)
        if slot_element is None:
            continue
        for child in list(slot_element):
            slot_element.remove(child)
        color = etree.SubElement(slot_element, DRAWINGML_NS + "srgbClr")
        color.set("val", value)
    theme_part._blob = etree.tostring(
        theme_root, xml_declaration=True, encoding="UTF-8", standalone=True
    )


def _apply_scheme_fill(shape, scheme_slot: str) -> None:
    shape_properties = shape._element.spPr
    for tag in ("solidFill", "gradFill", "noFill", "pattFill", "blipFill"):
        existing = shape_properties.find(DRAWINGML_NS + tag)
        if existing is not None:
            shape_properties.remove(existing)
    fill = shape_properties.makeelement(DRAWINGML_NS + "solidFill", {})
    fill.append(
        fill.makeelement(DRAWINGML_NS + "schemeClr", {"val": scheme_slot})
    )
    shape_properties.insert(1, fill)


def _append_entrance_sequence(slide, shape_ids: list[int]) -> None:
    """Emit a `p:timing` main sequence with click, with, and after triggers.

    python-pptx models no animation timing at all, so the tree is written by
    hand. Node types match the three triggers the importer must distinguish.
    """
    node_types = ["clickEffect", "withEffect", "afterEffect"]
    slide_element = slide._element
    timing = slide_element.makeelement(PRESENTATION_NS + "timing", {})
    time_node_list = timing.makeelement(PRESENTATION_NS + "tnLst", {})

    root_par = time_node_list.makeelement(PRESENTATION_NS + "par", {})
    root_ctn = root_par.makeelement(
        PRESENTATION_NS + "cTn",
        {"id": "1", "dur": "indefinite", "restart": "never", "nodeType": "tmRoot"},
    )
    root_children = root_ctn.makeelement(PRESENTATION_NS + "childTnLst", {})

    sequence_par = root_children.makeelement(PRESENTATION_NS + "par", {})
    sequence_ctn = sequence_par.makeelement(
        PRESENTATION_NS + "cTn",
        {"id": "2", "dur": "indefinite", "nodeType": "mainSeq"},
    )
    sequence_children = sequence_ctn.makeelement(
        PRESENTATION_NS + "childTnLst", {}
    )

    next_id = 3
    for index, shape_id in enumerate(shape_ids):
        effect_par = sequence_children.makeelement(PRESENTATION_NS + "par", {})
        effect_ctn = effect_par.makeelement(
            PRESENTATION_NS + "cTn",
            {
                "id": str(next_id),
                "dur": "500",
                "fill": "hold",
                "nodeType": node_types[index % len(node_types)],
            },
        )
        next_id += 1

        start_conditions = effect_ctn.makeelement(
            PRESENTATION_NS + "stCondLst", {}
        )
        condition = start_conditions.makeelement(
            PRESENTATION_NS + "cond", {"delay": str(index * 250)}
        )
        start_conditions.append(condition)
        effect_ctn.append(start_conditions)

        effect_children = effect_ctn.makeelement(
            PRESENTATION_NS + "childTnLst", {}
        )
        animation_effect = effect_children.makeelement(
            PRESENTATION_NS + "animEffect",
            {"transition": "in", "filter": "fade"},
        )
        behaviour = animation_effect.makeelement(PRESENTATION_NS + "cBhvr", {})
        common = behaviour.makeelement(
            PRESENTATION_NS + "cTn", {"id": str(next_id), "dur": "500"}
        )
        next_id += 1
        target = behaviour.makeelement(PRESENTATION_NS + "tgtEl", {})
        shape_target = target.makeelement(
            PRESENTATION_NS + "spTgt", {"spid": str(shape_id)}
        )
        target.append(shape_target)
        behaviour.append(common)
        behaviour.append(target)
        animation_effect.append(behaviour)
        effect_children.append(animation_effect)
        effect_ctn.append(effect_children)
        effect_par.append(effect_ctn)
        sequence_children.append(effect_par)

    sequence_ctn.append(sequence_children)
    sequence_par.append(sequence_ctn)
    root_children.append(sequence_par)
    root_ctn.append(root_children)
    root_par.append(root_ctn)
    time_node_list.append(root_par)
    timing.append(time_node_list)
    slide_element.append(timing)


def _append_transition(
    slide, kind: str, duration_ms: int, direction: str | None = None
) -> None:
    slide_element = slide._element
    transition = slide_element.makeelement(
        PRESENTATION_NS + "transition", {"dur": str(duration_ms)}
    )
    attributes = {} if direction is None else {"dir": direction}
    transition.append(
        transition.makeelement(PRESENTATION_NS + kind, attributes)
    )
    timing = slide_element.find(PRESENTATION_NS + "timing")
    if timing is None:
        slide_element.append(transition)
    else:
        slide_element.insert(list(slide_element).index(timing), transition)


def _append_footer_placeholders(slide) -> None:
    """Add footer, date and slide-number placeholders to the slide tree."""
    shape_tree = slide.shapes._spTree
    specs = [
        ("ftr", 10, "Confidential draft", Emu(914400), Emu(6172200)),
        ("dt", 11, "2026-01-01", Emu(4572000), Emu(6172200)),
        ("sldNum", 12, "1", Emu(8229600), Emu(6172200)),
    ]
    for placeholder_type, shape_id, text, left, top in specs:
        shape = shape_tree.makeelement(PRESENTATION_NS + "sp", {})
        non_visual = shape.makeelement(PRESENTATION_NS + "nvSpPr", {})
        common = non_visual.makeelement(
            PRESENTATION_NS + "cNvPr",
            {"id": str(shape_id), "name": placeholder_type + " placeholder"},
        )
        shape_non_visual = non_visual.makeelement(
            PRESENTATION_NS + "cNvSpPr", {}
        )
        application = non_visual.makeelement(PRESENTATION_NS + "nvPr", {})
        application.append(
            application.makeelement(
                PRESENTATION_NS + "ph", {"type": placeholder_type}
            )
        )
        non_visual.append(common)
        non_visual.append(shape_non_visual)
        non_visual.append(application)

        shape_properties = shape.makeelement(PRESENTATION_NS + "spPr", {})
        transform = shape_properties.makeelement(DRAWINGML_NS + "xfrm", {})
        transform.append(
            transform.makeelement(
                DRAWINGML_NS + "off", {"x": str(left), "y": str(top)}
            )
        )
        transform.append(
            transform.makeelement(
                DRAWINGML_NS + "ext", {"cx": "2743200", "cy": "365760"}
            )
        )
        shape_properties.append(transform)

        text_body = shape.makeelement(PRESENTATION_NS + "txBody", {})
        text_body.append(text_body.makeelement(DRAWINGML_NS + "bodyPr", {}))
        text_body.append(text_body.makeelement(DRAWINGML_NS + "lstStyle", {}))
        paragraph = text_body.makeelement(DRAWINGML_NS + "p", {})
        run = paragraph.makeelement(DRAWINGML_NS + "r", {})
        run_text = run.makeelement(DRAWINGML_NS + "t", {})
        run_text.text = text
        run.append(run_text)
        paragraph.append(run)
        text_body.append(paragraph)

        shape.append(non_visual)
        shape.append(shape_properties)
        shape.append(text_body)
        shape_tree.append(shape)

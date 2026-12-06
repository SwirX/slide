"""Shape, geometry, fill and effect fixtures."""

from __future__ import annotations

from pathlib import Path

from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.util import Emu, Pt

from .common import add_blank_slide, new_presentation, save_normalized

DRAWINGML_NS = "{http://schemas.openxmlformats.org/drawingml/2006/main}"

PRESET_SHAPES = [
    MSO_SHAPE.RECTANGLE,
    MSO_SHAPE.ROUNDED_RECTANGLE,
    MSO_SHAPE.OVAL,
    MSO_SHAPE.ISOSCELES_TRIANGLE,
    MSO_SHAPE.STAR_5_POINT,
]


def build_shapes_presets(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    for index, preset in enumerate(PRESET_SHAPES):
        shape = slide.shapes.add_shape(
            preset,
            Emu(457200 + index * 2286000),
            Emu(1371600),
            Emu(1828800),
            Emu(1828800),
        )
        shape.fill.solid()
        shape.fill.fore_color.rgb = RGBColor(0x21, 0x96, 0xF3)
        shape.line.color.rgb = RGBColor(0x0D, 0x47, 0xA1)
        shape.line.width = Pt(2)
        shape.text_frame.text = str(index)
    save_normalized(presentation, destination)


def build_shapes_rotated(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    for index, rotation in enumerate([0, 30, 45, 90, 135]):
        shape = slide.shapes.add_shape(
            MSO_SHAPE.RECTANGLE,
            Emu(457200 + index * 2286000),
            Emu(1828800),
            Emu(1600200),
            Emu(914400),
        )
        shape.rotation = rotation
        shape.fill.solid()
        shape.fill.fore_color.rgb = RGBColor(0x4C, 0xAF, 0x50)
    save_normalized(presentation, destination)


def build_freeform(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    builder = slide.shapes.build_freeform(Emu(1828800), Emu(1371600))
    builder.add_line_segments(
        [
            (Emu(4572000), Emu(1371600)),
            (Emu(5486400), Emu(3200400)),
            (Emu(3200400), Emu(4572000)),
            (Emu(914400), Emu(3200400)),
        ],
        close=True,
    )
    shape = builder.convert_to_shape()
    shape.fill.solid()
    shape.fill.fore_color.rgb = RGBColor(0xFF, 0x98, 0x00)
    shape.line.color.rgb = RGBColor(0xE6, 0x51, 0x00)
    save_normalized(presentation, destination)


def build_gradients_effects(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)

    gradient_shape = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Emu(914400), Emu(1371600), Emu(4114800), Emu(2743200)
    )
    gradient_shape.fill.gradient()
    gradient_shape.fill.gradient_angle = 45.0
    stops = gradient_shape.fill.gradient_stops
    stops[0].color.rgb = RGBColor(0x67, 0x3A, 0xB7)
    stops[0].position = 0.0
    stops[1].color.rgb = RGBColor(0x00, 0xBC, 0xD4)
    stops[1].position = 1.0

    shadow_shape = slide.shapes.add_shape(
        MSO_SHAPE.OVAL, Emu(6096000), Emu(1371600), Emu(2743200), Emu(2743200)
    )
    shadow_shape.fill.solid()
    shadow_shape.fill.fore_color.rgb = RGBColor(0xFF, 0xC1, 0x07)
    _apply_outer_shadow(shadow_shape)

    save_normalized(presentation, destination)


def build_pattern_fill(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    shape = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Emu(1828800), Emu(1371600), Emu(5486400), Emu(2743200)
    )
    _apply_pattern_fill(shape, preset="ltUpDiag", fg="9C27B0", bg="F3E5F5")
    save_normalized(presentation, destination)


def build_grouped_shapes(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    outer = slide.shapes.add_group_shape()

    inner_left = outer.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Emu(914400), Emu(1371600), Emu(1828800), Emu(1371600)
    )
    inner_left.fill.solid()
    inner_left.fill.fore_color.rgb = RGBColor(0xF4, 0x43, 0x36)

    nested = outer.shapes.add_group_shape()
    nested_a = nested.shapes.add_shape(
        MSO_SHAPE.OVAL, Emu(3200400), Emu(1371600), Emu(1371600), Emu(1371600)
    )
    nested_a.fill.solid()
    nested_a.fill.fore_color.rgb = RGBColor(0x3F, 0x51, 0xB5)

    nested_b = nested.shapes.add_shape(
        MSO_SHAPE.OVAL, Emu(4937760), Emu(1371600), Emu(1371600), Emu(1371600)
    )
    nested_b.fill.solid()
    nested_b.fill.fore_color.rgb = RGBColor(0x00, 0x96, 0x88)

    save_normalized(presentation, destination)


def build_lines_connectors(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    for index, dash in enumerate(["solid", "dash", "sysDot"]):
        connector = slide.shapes.add_connector(
            1,
            Emu(914400),
            Emu(1371600 + index * 914400),
            Emu(8229600),
            Emu(1371600 + index * 914400),
        )
        connector.line.color.rgb = RGBColor(0x21, 0x21, 0x21)
        connector.line.width = Pt(3)
        _apply_line_dash(connector, dash)
    save_normalized(presentation, destination)


def _apply_outer_shadow(shape) -> None:
    """Insert `a:effectLst/a:outerShdw`; python-pptx has no shadow writer."""
    shape_properties = shape._element.spPr
    effect_list = shape_properties.find(DRAWINGML_NS + "effectLst")
    if effect_list is None:
        effect_list = shape_properties.makeelement(
            DRAWINGML_NS + "effectLst", {}
        )
        shape_properties.append(effect_list)
    shadow = effect_list.makeelement(
        DRAWINGML_NS + "outerShdw",
        {"blurRad": "76200", "dist": "50800", "dir": "2700000", "algn": "tl"},
    )
    color = shadow.makeelement(DRAWINGML_NS + "srgbClr", {"val": "000000"})
    alpha = color.makeelement(DRAWINGML_NS + "alpha", {"val": "40000"})
    color.append(alpha)
    shadow.append(color)
    effect_list.append(shadow)


def _apply_pattern_fill(shape, preset: str, fg: str, bg: str) -> None:
    """Insert `a:pattFill`; python-pptx exposes no pattern fill writer."""
    shape_properties = shape._element.spPr
    for tag in ("solidFill", "gradFill", "noFill", "blipFill", "pattFill"):
        existing = shape_properties.find(DRAWINGML_NS + tag)
        if existing is not None:
            shape_properties.remove(existing)
    pattern = shape_properties.makeelement(
        DRAWINGML_NS + "pattFill", {"prst": preset}
    )
    foreground = pattern.makeelement(DRAWINGML_NS + "fgClr", {})
    foreground.append(
        foreground.makeelement(DRAWINGML_NS + "srgbClr", {"val": fg})
    )
    background = pattern.makeelement(DRAWINGML_NS + "bgClr", {})
    background.append(
        background.makeelement(DRAWINGML_NS + "srgbClr", {"val": bg})
    )
    pattern.append(foreground)
    pattern.append(background)
    shape_properties.insert(1, pattern)


def _apply_line_dash(shape, dash_value: str) -> None:
    line_properties = shape._element.spPr.find(DRAWINGML_NS + "ln")
    if line_properties is None:
        return
    existing = line_properties.find(DRAWINGML_NS + "prstDash")
    if existing is not None:
        line_properties.remove(existing)
    line_properties.append(
        line_properties.makeelement(
            DRAWINGML_NS + "prstDash", {"val": dash_value}
        )
    )

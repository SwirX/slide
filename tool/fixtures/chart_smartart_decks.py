"""Chart and SmartArt-substitute fixtures.

SmartArt cannot be authored by python-pptx, so the SmartArt fixtures emit the
grouped-shape drawing PowerPoint itself falls back to. That is exactly the
representation the importer must convert, so the fixture is still faithful to
the code path under test.
"""

from __future__ import annotations

from pathlib import Path

from pptx.chart.data import CategoryChartData, XyChartData
from pptx.dml.color import RGBColor
from pptx.enum.chart import XL_CHART_TYPE, XL_LEGEND_POSITION
from pptx.enum.shapes import MSO_SHAPE
from pptx.util import Emu, Pt

from .common import add_blank_slide, new_presentation, save_normalized


def build_charts_basic(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    data = CategoryChartData()
    data.categories = ["Q1", "Q2", "Q3", "Q4"]
    data.add_series("Revenue", (12.4, 15.1, 13.8, 18.2))
    data.add_series("Cost", (8.1, 9.4, 8.9, 11.0))

    graphic_frame = slide.shapes.add_chart(
        XL_CHART_TYPE.COLUMN_CLUSTERED,
        Emu(914400),
        Emu(914400),
        Emu(9144000),
        Emu(4572000),
        data,
    )
    chart = graphic_frame.chart
    chart.has_legend = True
    chart.legend.position = XL_LEGEND_POSITION.BOTTOM
    chart.legend.include_in_layout = False
    save_normalized(presentation, destination)


def build_charts_pie(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    data = CategoryChartData()
    data.categories = ["Alpha", "Beta", "Gamma"]
    data.add_series("Share", (0.45, 0.35, 0.20))

    graphic_frame = slide.shapes.add_chart(
        XL_CHART_TYPE.PIE,
        Emu(2286000),
        Emu(914400),
        Emu(5486400),
        Emu(4572000),
        data,
    )
    chart = graphic_frame.chart
    chart.has_legend = True
    chart.legend.position = XL_LEGEND_POSITION.RIGHT
    chart.legend.include_in_layout = False
    plot = chart.plots[0]
    plot.has_data_labels = True
    save_normalized(presentation, destination)


def build_charts_line(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    data = CategoryChartData()
    data.categories = ["Jan", "Feb", "Mar", "Apr", "May"]
    data.add_series("Sessions", (120, 180, 150, 210, 260))

    slide.shapes.add_chart(
        XL_CHART_TYPE.LINE_MARKERS,
        Emu(914400),
        Emu(914400),
        Emu(9144000),
        Emu(4572000),
        data,
    )
    save_normalized(presentation, destination)


def build_charts_area_scatter(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)

    area_data = CategoryChartData()
    area_data.categories = ["W1", "W2", "W3"]
    area_data.add_series("Load", (4.2, 6.8, 5.1))
    slide.shapes.add_chart(
        XL_CHART_TYPE.AREA,
        Emu(457200),
        Emu(914400),
        Emu(5486400),
        Emu(4572000),
        area_data,
    )

    scatter_data = XyChartData()
    scatter_series = scatter_data.add_series("Points")
    for x_value, y_value in [(1.0, 1.0), (2.0, 4.0), (3.0, 9.0), (4.0, 16.0)]:
        scatter_series.add_data_point(x_value, y_value)
    slide.shapes.add_chart(
        XL_CHART_TYPE.XY_SCATTER,
        Emu(6248400),
        Emu(914400),
        Emu(5486400),
        Emu(4572000),
        scatter_data,
    )
    save_normalized(presentation, destination)


def build_smartart_process(destination: Path) -> None:
    """Process diagram as the grouped-shape fallback PowerPoint emits."""
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    group = slide.shapes.add_group_shape()
    labels = ["Collect", "Transform", "Publish"]
    for index, label in enumerate(labels):
        box = group.shapes.add_shape(
            MSO_SHAPE.CHEVRON,
            Emu(914400 + index * 3200400),
            Emu(2286000),
            Emu(2971800),
            Emu(1371600),
        )
        box.fill.solid()
        box.fill.fore_color.rgb = RGBColor(0x1E, 0x88, 0xE5)
        box.text_frame.text = label
        box.text_frame.paragraphs[0].runs[0].font.size = Pt(18)
        box.text_frame.paragraphs[0].runs[0].font.color.rgb = RGBColor(
            0xFF, 0xFF, 0xFF
        )
    save_normalized(presentation, destination)


def build_smartart_cycle(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    group = slide.shapes.add_group_shape()
    positions = [
        (Emu(5029200), Emu(914400)),
        (Emu(7315200), Emu(3200400)),
        (Emu(5029200), Emu(4572000)),
        (Emu(2743200), Emu(3200400)),
    ]
    for index, (left, top) in enumerate(positions):
        node = group.shapes.add_shape(
            MSO_SHAPE.OVAL, left, top, Emu(1828800), Emu(1828800)
        )
        node.fill.solid()
        node.fill.fore_color.rgb = RGBColor(0x00, 0x89, 0x7B)
        node.text_frame.text = "Stage " + str(index + 1)
        node.text_frame.paragraphs[0].runs[0].font.size = Pt(14)
        node.text_frame.paragraphs[0].runs[0].font.color.rgb = RGBColor(
            0xFF, 0xFF, 0xFF
        )
    save_normalized(presentation, destination)


def build_smartart_hierarchy(destination: Path) -> None:
    presentation = new_presentation()
    slide = add_blank_slide(presentation)
    group = slide.shapes.add_group_shape()

    root = group.shapes.add_shape(
        MSO_SHAPE.ROUNDED_RECTANGLE,
        Emu(4572000),
        Emu(685800),
        Emu(3048000),
        Emu(1143000),
    )
    root.fill.solid()
    root.fill.fore_color.rgb = RGBColor(0x5E, 0x35, 0xB1)
    root.text_frame.text = "Root"

    for index in range(3):
        child = group.shapes.add_shape(
            MSO_SHAPE.ROUNDED_RECTANGLE,
            Emu(1371600 + index * 3505200),
            Emu(3200400),
            Emu(2743200),
            Emu(1143000),
        )
        child.fill.solid()
        child.fill.fore_color.rgb = RGBColor(0x7E, 0x57, 0xC2)
        child.text_frame.text = "Child " + str(index + 1)

    save_normalized(presentation, destination)

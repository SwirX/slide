# Slide

A premium, minimalist presentation editor for Linux. Figma-inspired UI, PPTX
import/export, PDF export, animated playback — a PowerPoint-class tool with the
clean aesthetic of a modern design application.

## Features

- **PPTX fidelity**: import real-world `.pptx` decks (text runs, 187 shapes,
  tables, images, charts, transitions, speaker notes), export back to `.pptx`.
- **Rich text**: per-run fonts, colours, bold/italic/underline/strikethrough,
  paragraph spacing, bullet lists, autofit.
- **187 OOXML preset shapes + freeform paths** via drag-to-draw.
- **Data-bound charts** (column, bar, line, pie, doughnut, area, scatter) that
  round-trip cached values through chart parts.
- **Tables** with merged cells, border control, fills.
- **Image workflow**: crop insets, aspect-locked scaling.
- **Animation timeline** with spring curves, After Effects-style keyframes,
  per-element stagger.
- **Transitions**: morph, fade, wipe, push, cover, reveal.
- **PDF export**: slide-by-slide rasterised PDF.
- **Themes**: imported `clrScheme` colours and fonts preserved; defaults for
  new decks.
- **Presenter view** with next-slide preview, timer, speaker notes.
- **Settings** with performance tiers, FPS/RAM HUD.
- **Undo/redo** structural sharing.
- **MCP support**: run the app as an MCP server so AI agents can create,
  edit, and export decks headlessly.
- **Native MediaPipe**: video/audio placeholders degrade gracefully.

## Getting started

```bash
flutter pub get
flutter run -d linux
```

## MCP server mode

Slide can act as an MCP (Model Context Protocol) server. AI clients that
speak JSON-RPC over stdio can use it to programmatically create, edit,
export, and import presentations.

Run the app as a headless MCP server (no GUI opens):

```bash
flutter run -d linux -- --mcp
```

Or after building a release:

```bash
./build/linux/x64/release/bundle/slide --mcp
```

> Note: on Linux, the Flutter engine prints a single line
> (`package:media_kit_libs_linux registered.`) to stdout before the first
> JSON-RPC message. MCP clients that search for the first line beginning
> with `{` will tolerate this preamble; for strict parsers you can wrap
> the invocation (`./slide --mcp 2>&1 | grep -n '^{'`).

The server speaks MCP (JSON-RPC 2.0) over stdin/stdout. Configure your MCP
client (opencode, Claude Desktop) to start this command as a subprocess.

### Supported tools

Authoring flow: `create_presentation` → `build_slide` per slide →
`get_deck` to verify → `save_presentation` and/or `export_pptx`.

| Tool | Description |
|------|-------------|
| `create_presentation` | Start a new deck |
| `load_presentation` | Load a `.sldeck` from disk |
| `import_pptx` | Import `.pptx`, replacing the current deck |
| `save_presentation` | Write a `.sldeck` bundle (media + fonts embedded) |
| `export_pptx` | Write a `.pptx` file |
| `get_deck` | Full read: every slide, every element, geometry in pixels |
| `get_slide` | Full read of one slide, with element ids |
| `build_slide` | Create a slide with many elements in **one** call |
| `add_slide` | Append a slide |
| `remove_slide` | Delete a slide |
| `move_slide` | Reorder a slide |
| `duplicate_slide` | Copy a slide; element ids are regenerated |
| `add_text` | Add a styled text box |
| `add_shape` | Add a shape by OOXML geometry name |
| `add_image` | Add an image from disk |
| `add_chart` | Add a data-bound chart |
| `add_table` | Add a table from row-major cell text |
| `update_element` | Move, restyle or retext one element |
| `remove_element` | Delete one element |
| `set_slide_background` | Set the slide background colour |
| `set_slide_notes` | Set speaker notes |
| `set_slide_transition` | Set fade / wipe / push / cover / reveal / morph |
| `set_theme` | Set theme colours (`accent1`…`accent6`, `dk1`, `lt1`…) and fonts |
| `set_slide_size` | Resize the stage; existing content is rescaled |
| `list_geometry_presets` | List valid shape preset names, with a filter |

Every tool returns a JSON payload both as MCP text content and as
`structuredContent`, so an agent can either read it or parse it. Failures come
back as JSON-RPC errors whose message says what to do next.

`build_slide` is the one to reach for when assembling a slide: one round trip
instead of one per element, and a malformed element rejects the whole slide
rather than leaving half of it on the deck.

Stage coordinates are **pixels**, and the stage is 1600×900 unless
`set_slide_size` changes it. Elements default to being centred when no
position is given.

### Example (opencode)

Add to `.opencode/opencode.json`:

```json
{
  "mcpServers": {
    "slide": {
      "type": "stdio",
      "command": "flutter",
      "args": ["run", "-d", "linux", "--", "--mcp"]
    }
  }
}
```

An AI agent can then say:
> Create a slide deck called "Q2 Launch", add three slides — Title,
> Overview, and Roadmap — with a chart on the first and a table on the
> second. Export it as `launch.pptx`.

## Project layout

```
lib/
  app/            Application shell, routes, branding
  core/           Services (documents, settings, persistence)
  di/             Riverpod providers
  document/       Domain models, commands, templates
  editor/         Canvas, history, interaction, selection
  mcp/            MCP server: JSON-RPC over stdin/stdout
  ooxml/          PPTX import/export engine
  ui/             Pages, components, design tokens
test/
  fixtures/       Curated PPTX test corpus
tool/             Release + benchmark utilities
```

## Format

The primary document format is `.sldeck` — a zip containing `sldeck.json`
(the full document model), media assets, and embedded fonts. `.pptx` is the
OOXML bridge: the importer reads cached values from chart parts, and the
exporter writes a valid package that round-trips without loss.

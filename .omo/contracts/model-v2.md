# Document Model v2 — Contract Specification

Status: FROZEN (Wave 0). Any change after freeze requires an explicit re-freeze note in
`.omo/notepads/pptx-parity-overhaul/`.

Scope: every new and changed class in `lib/document/models/` required to represent PowerPoint
content losslessly enough to round-trip, plus the `sldeck-1` to `sldeck-2` migration.

Units: all geometry stored in **logical pixels** (stage space). EMU conversion happens only at the
OOXML IO boundary (`UnitConverter`, see `.omo/contracts/ooxml-api.md`). Table column widths and
border widths are the single exception and are stored in EMU because PowerPoint authors them as
exact integers and any px round-trip loses column alignment.

Colors: `#RRGGBB` uppercase strings. `null` means "inherit from theme or parent".
Alpha is a separate `double` in 0.0..1.0 where it exists.

---

## Section 1 — New classes

### 1.1 Rich text

#### TextRun
File: `lib/document/models/text/text_run.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| text | String | required | `t` |
| style | RunStyle | required | `s` |

A run is the smallest unit of uniformly styled text. Empty-string runs are legal and preserved
because PowerPoint uses them to carry trailing formatting.

#### RunStyle
File: `lib/document/models/text/run_style.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| fontSize | int | 16 | `sz` |
| fontFamily | String | `Inter` | `ff` |
| fontWeight | int | 400 | `fw` |
| italic | bool | false | `i` |
| underline | bool | false | `u` |
| strikethrough | bool | false | `st` |
| colorHex | String? | null | `c` |
| latinFont | String? | null | `lf` |

`latinFont` preserves the OOXML `a:latin@typeface` separately from the resolved `fontFamily` so
export can emit the original typeface even when the app substituted a locally available font.

#### ParagraphStyle
File: `lib/document/models/text/paragraph_style.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| align | String | `left` | `al` |
| bullet | BulletConfig? | null | `bu` |
| level | int | 0 | `lvl` |
| lineSpacing | double? | null | `ls` |
| spaceBefore | double? | null | `sb` |
| spaceAfter | double? | null | `sa` |

`align` accepts `left`, `center`, `right`, `justify`. `level` is clamped to 0..8 (OOXML allows nine
outline levels). `lineSpacing` null means single spacing; a value is a multiplier, not points.
`spaceBefore`/`spaceAfter` are logical pixels.

#### BulletConfig
File: `lib/document/models/text/bullet_config.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| type | String | `buNone` | `ty` |
| char | String? | null | `ch` |
| numType | String? | null | `nt` |
| startAt | int? | null | `sa` |

`type` accepts `buNone`, `buChar`, `buAutoNum`. `char` carries the literal glyph for `buChar`.
`numType` carries the OOXML autonumber scheme verbatim (`arabicPeriod`, `alphaLcParenR`, …) so
export is lossless even for schemes the renderer approximates.

#### AutofitConfig
File: `lib/document/models/text/autofit_config.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| mode | String | `none` | `m` |
| fontScale | double | 1.0 | `fs` |
| lineSpacingReduction | double | 1.0 | `lsr` |

`mode` accepts `none` (`a:noAutofit`), `shrink` (`a:normAutofit`), `autoSize` (`a:spAutoFit`).
Both scale factors are stored as multipliers in 0.0..1.0 even though OOXML persists them as
per-mille integers; the conversion lives in `UnitConverter.pctToDouble`.

### 1.2 Tables

#### GridCol
File: `lib/document/models/table/table_grid.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| width | double (EMU) | required | `w` |

#### GridRow
File: `lib/document/models/table/table_grid.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| height | double? (EMU) | null | `h` |

`null` height means "size to content".

#### TableGrid
File: `lib/document/models/table/table_grid.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| columns | List\<GridCol\> | required | `cols` |
| rows | List\<GridRow\> | required | `rows` |

#### BorderStyle
File: `lib/document/models/table/cell_borders.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| width | double (EMU) | required | `w` |
| colorHex | String | required | `c` |
| dashType | String | `solid` | `d` |

`dashType` accepts `solid`, `dash`, `dot`, `dashDot`, `lgDash`, `sysDash`, `sysDot`.

#### CellBorders
File: `lib/document/models/table/cell_borders.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| top | BorderStyle? | null | `t` |
| bottom | BorderStyle? | null | `b` |
| left | BorderStyle? | null | `l` |
| right | BorderStyle? | null | `r` |

#### TableCell
File: `lib/document/models/table/table_cell.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| textRuns | List\<TextRun\> | `const []` | `runs` |
| paragraphStyle | ParagraphStyle | `ParagraphStyle()` | `ps` |
| rowSpan | int | 1 | `rs` |
| gridSpan | int | 1 | `gs` |
| fill | FillModel? | null | `f` |
| borders | CellBorders? | null | `bd` |
| vMerge | int? | null | `vm` |
| hMerge | int? | null | `hm` |

`rowSpan`/`gridSpan` are the anchor-cell spans. `vMerge`/`hMerge` mark continuation cells and hold
the row/column index of their anchor; a continuation cell keeps an empty `textRuns` and is skipped
by the painter. Both representations are stored because PowerPoint writes both and dropping either
one breaks round-trip for irregular grids.

#### TableElement extends Element
File: `lib/document/models/table/table_element.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| grid | TableGrid | required | `grid` |
| rows | List\<List\<TableCell\>\> | required | `cells` |
| firstRow | bool | false | `fr` |
| bandRow | bool | false | `br` |

`type` is fixed to `ElementType.table`. `rows.length` must equal `grid.rows.length` and every inner
list length must equal `grid.columns.length`; the importer normalizes irregular input and records a
warning rather than throwing.

### 1.3 Charts

#### ChartType
File: `lib/document/models/chart/chart_element.dart`

`enum ChartType { bar, column, line, pie, doughnut, area, scatter }`

`bar` is horizontal, `column` is vertical, matching OOXML `barDir` `bar`/`col`.

#### ChartSeries
File: `lib/document/models/chart/chart_series.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| name | String | required | `n` |
| values | List\<num\> | required | `v` |
| colorHex | String? | null | `c` |

`colorHex` null means "assign from theme accent cycle by series index".

#### ChartElement extends Element
File: `lib/document/models/chart/chart_element.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| chartType | ChartType | required | `ct` |
| categories | List\<String\> | `const []` | `cats` |
| series | List\<ChartSeries\> | `const []` | `ser` |
| showLegend | bool | true | `leg` |
| legendPos | String | `b` | `lp` |
| showValueLabels | bool | false | `vl` |

`type` is fixed to `ElementType.chart`. `legendPos` accepts `t`, `b`, `l`, `r`, `tr`.
Charts are data-bound: values live in the model, not in a rasterized snapshot, so editing a series
repaints natively.

### 1.4 SmartArt

#### SmartArtLayoutId
File: `lib/document/models/smartart/smart_art_element.dart`

`enum SmartArtLayoutId { list, process, cycle, hierarchy, pyramid, matrix }`

#### SmartArtNode
File: `lib/document/models/smartart/smart_art_node.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| text | String | required | `t` |
| children | List\<SmartArtNode\> | `const []` | `ch` |
| colorHex | String? | null | `c` |

#### SmartArtElement extends Element
File: `lib/document/models/smartart/smart_art_element.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| layoutId | SmartArtLayoutId | required | `lid` |
| nodes | List\<SmartArtNode\> | `const []` | `nodes` |
| fallback | FallbackStrategy | `FallbackStrategy.groupShapes` | `fb` |

`type` is fixed to `ElementType.smartArt`. `fallback` records what the importer did with a diagram
whose layout is outside the six native layouts, so the fidelity report can name it.

### 1.5 Geometry

#### PathOp
File: `lib/document/models/geometry/path_op.dart`

Sealed hierarchy. Coordinates are normalized 0.0..1.0 relative to the element bounding box so a
custom path scales with resize.

| Variant | Fields | JSON |
|---|---|---|
| MoveTo | x, y | `{"op":"m","x":…,"y":…}` |
| LineTo | x, y | `{"op":"l","x":…,"y":…}` |
| CubicTo | x1, y1, x2, y2, x, y | `{"op":"c","x1":…,"y1":…,"x2":…,"y2":…,"x":…,"y":…}` |
| Close | none | `{"op":"z"}` |

#### GeometryRef
File: `lib/document/models/geometry/geometry_ref.dart`

Sealed hierarchy discriminated by JSON key `k`.

| Variant | Fields | JSON key `k` | Purpose |
|---|---|---|---|
| GeometryPreset | id: String, adjustValues: Map\<String, double\> | `preset` | one of the 187 OOXML `prstGeom` presets, with `a:avLst` adjust handles |
| GeometryPath | specs: List\<PathOp\> | `path` | `a:custGeom` freeform |
| GeometryLegacy | shapeType: String | `legacy` | pre-v2 `ShapeElement.shapeType` strings (`line`, `arrow`, `circle`, `triangle`, `star`, `rect`) |

`GeometryLegacy` exists so `sldeck-1` shapes migrate without guessing a preset id; the renderer
keeps its existing legacy painter for that variant.

### 1.6 Fills

#### GradientStop
File: `lib/document/models/paint/fill_model.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| position | double | required | `p` |
| colorHex | String | required | `c` |
| alpha | double | 1.0 | `a` |

`position` is 0.0..1.0.

#### TileMode
File: `lib/document/models/paint/fill_model.dart`

`enum TileMode { stretch, tile, tileMirror }`

#### FillModel
File: `lib/document/models/paint/fill_model.dart`

Sealed hierarchy discriminated by JSON key `k`.

| Variant | Fields | JSON key `k` |
|---|---|---|
| SolidFill | colorHex: String, alpha: double (1.0) | `solid` |
| GradientFill | type: String (`linear`/`radial`/`rect`/`path`), angle: double (deg), stops: List\<GradientStop\>, tile: TileMode (`stretch`) | `grad` |
| PatternFill | type: String (OOXML `a:pattFill@prst`), fgHex: String, bgHex: String | `patt` |
| PictureFill | assetRef: String, mode: String (`stretch`/`tile`) | `pic` |

`assetRef` is a `DeckAsset` id, matching the existing asset pipeline in `deck_asset.dart`.

### 1.7 Effects

#### EffectModel
File: `lib/document/models/paint/effect_model.dart`

Sealed hierarchy discriminated by JSON key `k`.

| Variant | Fields | JSON key `k` |
|---|---|---|
| NoEffect | none | `none` |
| OuterShadow | blur: double, dist: double, dir: double (deg), colorHex: String, alpha: double | `outer` |
| InnerShadow | blur: double, dist: double, dir: double (deg), colorHex: String, alpha: double | `inner` |

`blur` and `dist` are logical pixels. `dir` is degrees clockwise from the positive x axis, matching
OOXML `@dir` after `UnitConverter.rotToDeg`.

### 1.8 Deck-level structures

#### SlideSize
File: `lib/document/models/deck/slide_size.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| width | double | 1600 | `w` |
| height | double | 900 | `h` |

Default is 16:9. A 4:3 deck imports as 1600x1200.

#### ThemeSlots
File: `lib/document/models/deck/theme_slots.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| clrScheme | Map\<String, String\> | `const {}` | `clr` |
| fontScheme | Map\<String, String\> | `const {}` | `fnt` |
| slideSize | SlideSize | `SlideSize()` | `size` |

`clrScheme` keys are the twelve OOXML slots: `dk1`, `lt1`, `dk2`, `lt2`, `accent1`..`accent6`,
`hlink`, `folHlink`. `fontScheme` keys are `major` and `minor`.

#### PlaceholderType
File: `lib/document/models/deck/placeholder_type.dart`

`enum PlaceholderType { title, subtitle, body, centerTitle, object, chart, table, media, date, footer, slideNumber }`

#### TransitionType
File: `lib/document/models/deck/transition_field.dart`

`enum TransitionType { none, morph, fade, wipe, push, cover, reveal }`

#### TransitionField
File: `lib/document/models/deck/transition_field.dart`

| Field | Type | Default | JSON key |
|---|---|---|---|
| type | TransitionType | `TransitionType.none` | `ty` |
| direction | String? | null | `dir` |
| durationMs | int | 500 | `ms` |

`direction` accepts `l`, `r`, `u`, `d`, `ld`, `lu`, `rd`, `ru` matching OOXML `@dir`, and is
ignored for `none`, `morph`, and `fade`.

#### FallbackStrategy
File: `lib/document/models/deck/fallback_strategy.dart`

`enum FallbackStrategy { renderAsImage, groupShapes, drop }`

| Value | Meaning |
|---|---|
| renderAsImage | feature rasterized into an ImageElement; visually faithful, not editable |
| groupShapes | feature decomposed into a GroupElement of native shapes; editable, approximate |
| drop | feature omitted; always recorded in the fidelity report |

---

## Section 2 — Changed classes

### 2.1 ElementType

File: `lib/core/constants/enums.dart`

Current: `{ text, image, video, audio, shape, pen, group }`

v2 adds three values, appended so existing `name`-based JSON stays stable:

`{ text, image, video, audio, shape, pen, group, table, chart, smartArt }`

### 2.2 Element

File: `lib/document/models/element.dart`

Additions:

| Field | Type | Default | JSON key |
|---|---|---|---|
| hyperlink | String? | null | `href` |
| effect | EffectModel | `NoEffect()` | `fx` |
| fillOverride | FillModel? | null | `fill2` |
| geometry | GeometryRef? | null | `geom` |

`fillColorHex` is retained. When `fillOverride` is non-null it wins; `fillColorHex` remains the
value the simple color picker edits and the value exported when the fill is solid. This keeps every
existing inspector control working unchanged.

`Element.fromJson` gains three cases in its type switch for `table`, `chart`, `smartArt`.

### 2.3 TextElement

File: `lib/document/models/text_element.dart`

v2 stores:

| Field | Type | Default | JSON key |
|---|---|---|---|
| runs | List\<TextRun\> | required | `runs` |
| paragraphStyle | ParagraphStyle | `ParagraphStyle()` | `ps` |
| autofit | AutofitConfig | `AutofitConfig()` | `af` |
| verticalAlignment | String | `top` | `verticalAlignment` |

The nine legacy fields become computed getters delegating to `runs.first.style` and
`paragraphStyle`:

| Legacy getter | Derivation |
|---|---|
| text | `runs.map((r) => r.text).join()` |
| fontSize | `runs.first.style.fontSize` (16 when runs empty) |
| fontFamily | `runs.first.style.fontFamily` |
| fontWeightValue | `runs.first.style.fontWeight` |
| isItalic | `runs.first.style.italic` |
| isUnderline | `runs.first.style.underline` |
| isStrikethrough | `runs.first.style.strikethrough` |
| horizontalAlignment | `paragraphStyle.align` |

A named constructor `TextElement.plain({text, fontSize, …})` reproduces the current constructor
signature exactly and wraps its arguments into a single run, so every existing call site compiles
untouched.

`copyWith` keeps all legacy parameters. When a legacy typography parameter is supplied, it is
applied uniformly to every run — the documented behaviour of "select all, change font".

`toJson` writes both shapes: `runs`/`ps`/`af` for v2 readers plus the flat legacy keys for
`sldeck-1` readers. `fromJson` prefers `runs` and falls back to the flat keys.

### 2.4 Slide

File: `lib/document/models/slide.dart`

Additions:

| Field | Type | Default | JSON key |
|---|---|---|---|
| transition | TransitionField | `TransitionField()` | `transition` |
| placeholderMap | Map\<String, PlaceholderType\> | `const {}` | `phMap` |

`morphTransition` and `morphDurationMs` are retained. When `morphTransition` is true the effective
transition is `morph` regardless of `transition.type`, so no existing deck changes behaviour.
`placeholderMap` maps element id to the placeholder slot it filled on import, enabling export to
re-emit `p:ph` and enabling layout-aware editing.

### 2.5 Presentation

File: `lib/document/models/presentation.dart`

Additions:

| Field | Type | Default | JSON key |
|---|---|---|---|
| slideSize | SlideSize | `SlideSize()` | `slideSize` |
| theme | ThemeSlots? | null | `theme` |

### 2.6 DeckManifest

File: `lib/document/models/deck_manifest.dart`

`currentFormatVersion` becomes `'sldeck-2'`. `'sldeck-1'` remains readable.

| Field | Change |
|---|---|
| formatVersion | default `'sldeck-2'` |
| migratedFrom | new, `String?`, default null, JSON key `migratedFrom` |

`migratedFrom` records the original version when a `sldeck-1` bundle was upgraded in memory, so the
save path can warn before overwriting an older file.

---

## Section 3 — PPTX feature traceability

Tier A = must-have, Tier B = should-have, Tier C = nice-to-have (per draft lines 116-120).

| PPTX feature | Tier | Model field(s) | Fallback policy |
|---|---|---|---|
| Rich text runs (`a:r`/`a:rPr`) | A | `TextElement.runs`, `RunStyle` | none needed |
| Font size (`sz`) | A | `RunStyle.fontSize` | none needed |
| Bold (`b`) | A | `RunStyle.fontWeight` (700) | none needed |
| Italic (`i`) | A | `RunStyle.italic` | none needed |
| Underline (`u`) | A | `RunStyle.underline` | dashed/wavy variants collapse to plain underline, recorded |
| Strikethrough (`strike`) | A | `RunStyle.strikethrough` | double-strike collapses to single, recorded |
| Run color (`solidFill` in `rPr`) | A | `RunStyle.colorHex` | theme reference resolved via `ThemeSlots.clrScheme` |
| Latin typeface (`a:latin`) | A | `RunStyle.latinFont` | missing font substituted at render, original preserved for export |
| Paragraph alignment (`algn`) | A | `ParagraphStyle.align` | `dist`/`thaiDist` map to `justify`, recorded |
| Outline level (`lvl`) | A | `ParagraphStyle.level` | levels above 8 clamped, recorded |
| Line spacing (`a:lnSpc`) | A | `ParagraphStyle.lineSpacing` | point-based spacing converted to multiplier using run font size |
| Space before/after (`spcBef`/`spcAft`) | A | `ParagraphStyle.spaceBefore/spaceAfter` | none needed |
| Character bullets (`buChar`) | A | `BulletConfig(type: buChar, char:)` | unknown bullet font falls back to inherited glyph, recorded |
| Auto-numbered bullets (`buAutoNum`) | A | `BulletConfig(type: buAutoNum, numType:, startAt:)` | unsupported scheme renders as `arabicPeriod`, original scheme preserved for export |
| No bullet (`buNone`) | A | `BulletConfig(type: buNone)` | none needed |
| Text autofit (`normAutofit`) | A | `AutofitConfig(mode: shrink, fontScale:, lineSpacingReduction:)` | none needed |
| Shape autofit (`spAutoFit`) | A | `AutofitConfig(mode: autoSize)` | none needed |
| Vertical anchor (`anchor`) | A | `TextElement.verticalAlignment` | none needed |
| 187 preset geometries (`prstGeom`) | A | `GeometryPreset(id:, adjustValues:)` | unknown preset id becomes `GeometryPreset('rect')`, recorded |
| Adjust handles (`a:avLst`) | A | `GeometryPreset.adjustValues` | none needed |
| Freeform paths (`custGeom`) | A | `GeometryPath(specs:)` | arc and quadratic segments converted to cubics |
| Rotation (`xfrm@rot`) | A | `Element.rotation` | none needed |
| Flip H/V (`xfrm@flipH/flipV`) | A | negative extents in `Element.boundingBox` normalized with rotation | none needed |
| Solid fill (`solidFill`) | A | `SolidFill` via `Element.fillOverride`, plus `Element.fillColorHex` | none needed |
| Gradient fill (`gradFill`) | A | `GradientFill(type:, angle:, stops:, tile:)` | `path` gradients render as radial, recorded |
| Pattern fill (`pattFill`) | A | `PatternFill(type:, fgHex:, bgHex:)` | unrenderable preset renders as `SolidFill(fgHex)`, recorded |
| Picture fill (`blipFill` on shape) | A | `PictureFill(assetRef:, mode:)` | none needed |
| No fill (`noFill`) | A | `SolidFill(alpha: 0)` | none needed |
| Line color/width (`a:ln`) | A | `Element.strokeColorHex`, `Element.strokeWidth` | dash patterns collapse to solid, recorded |
| Outer shadow (`outerShdw`) | A | `OuterShadow` | none needed |
| Inner shadow (`innerShdw`) | A | `InnerShadow` | none needed |
| Glow, reflection, soft edge | C | none | `FallbackStrategy.drop`, recorded per element |
| Tables (`a:tbl`) | A | `TableElement` | none needed |
| Column widths (`a:gridCol@w`) | A | `GridCol.width` (EMU) | none needed |
| Row heights (`a:tr@h`) | A | `GridRow.height` (EMU) | none needed |
| Cell spans (`gridSpan`/`rowSpan`) | A | `TableCell.gridSpan`/`rowSpan` | none needed |
| Merge continuation (`hMerge`/`vMerge`) | A | `TableCell.hMerge`/`vMerge` | irregular grid normalized to rectangular, recorded |
| Cell fill | A | `TableCell.fill` | none needed |
| Cell borders (`lnL`/`lnR`/`lnT`/`lnB`) | A | `TableCell.borders`, `BorderStyle` | none needed |
| Table style flags (`firstRow`/`bandRow`) | A | `TableElement.firstRow`/`bandRow` | full table-style part not read; explicit cell formatting wins, recorded |
| Pictures (`p:pic`/`blipFill`) | A | `ImageElement` + `DeckAsset` | none needed |
| Picture crop (`a:srcRect`) | A | `ImageElement` crop fields (l/t/r/b) | none needed |
| WMF/EMF media | C | none | `FallbackStrategy.renderAsImage` when a raster preview exists, else `drop`, recorded |
| Slide masters | A | `Slide.placeholderMap` + resolved element properties | inheritance flattened into slide elements; master part not editable |
| Slide layouts | A | `Slide.placeholderMap` + resolved element properties | same as masters |
| Placeholders (`p:ph`) | A | `PlaceholderType`, `Slide.placeholderMap` | unknown placeholder type maps to `object`, recorded |
| Theme color scheme (`a:clrScheme`) | A | `ThemeSlots.clrScheme` | none needed |
| Theme font scheme (`a:fontScheme`) | A | `ThemeSlots.fontScheme` | none needed |
| Slide size (`p:sldSz`) | A | `Presentation.slideSize`, `ThemeSlots.slideSize` | none needed |
| Hyperlinks (`a:hlinkClick`) | A | `Element.hyperlink` | internal slide-jump links stored as `slide:<id>`, recorded |
| Speaker notes (notesSlide) | A | `Slide.notes` | rich formatting in notes flattened to plain text, recorded |
| Headers and footers | A | `Slide.placeholderMap` with `footer`/`date`/`slideNumber` | none needed |
| Grouped shapes (`p:grpSp`) | A | `GroupElement` | nested groups preserved to full depth |
| Charts: bar/column | B | `ChartElement(chartType: bar/column)` | none needed |
| Charts: line | B | `ChartElement(chartType: line)` | none needed |
| Charts: pie/doughnut | B | `ChartElement(chartType: pie/doughnut)` | none needed |
| Charts: area | B | `ChartElement(chartType: area)` | none needed |
| Charts: scatter | B | `ChartElement(chartType: scatter)` | none needed |
| Chart cached values (`c:numCache`) | B | `ChartSeries.values` | none needed |
| Chart categories (`c:strCache`) | B | `ChartElement.categories` | none needed |
| Chart legend (`c:legend`) | B | `showLegend`, `legendPos` | none needed |
| Chart data labels (`c:dLbls`) | B | `showValueLabels` | per-point label overrides dropped, recorded |
| Embedded chart workbook (xlsx) | C | none | `FallbackStrategy.drop`; cached values are the source of truth, recorded |
| Chart types outside the seven | C | none | `FallbackStrategy.renderAsImage`, recorded |
| SmartArt: list/process/cycle/hierarchy/pyramid/matrix | C | `SmartArtElement(layoutId:, nodes:)` | none needed |
| SmartArt: other layouts | C | `SmartArtElement(fallback: groupShapes)` plus a `GroupElement` of native shapes from the diagram drawing part | `groupShapes`, recorded |
| WordArt text effects | C | `RunStyle` plus `EffectModel` on the element | unsupported warp dropped, recorded |
| Animations: entrance/emphasis/exit (`p:timing`) | A | `ElementAnimation` + `Keyframe` via `TimingCompiler` | unmapped effect id becomes a fade of equal duration, recorded |
| Animation triggers (onClick/withPrevious/afterPrevious) | A | `AnimationTrigger` | none needed |
| Animation delay and duration | A | `ElementAnimation.delayMs`/`durationMs` | none needed |
| Motion path animations | C | none | `FallbackStrategy.drop`, recorded |
| Transitions: fade/wipe/push/cover/reveal | A | `TransitionField(type:, direction:, durationMs:)` | none needed |
| Transitions: morph | A | `TransitionType.morph` plus existing `Slide.morphLinks` | none needed |
| Transitions outside the seven | C | none | mapped to `fade` with original duration, recorded |
| Video and audio (`p:pic` with media) | A | `VideoElement`/`AudioElement` + `DeckAsset` | unsupported codec keeps the poster frame, recorded |
| OLE embedded objects | C | none | `FallbackStrategy.renderAsImage` from the `p:pic` fallback image, recorded |
| Comments | C | none | `FallbackStrategy.drop`, recorded |
| Sections (`p14:sectionLst`) | C | none | `FallbackStrategy.drop`, recorded |
| Password-protected packages | C | none | import aborts with a named error; never a silent empty deck |

---

## Section 4 — Migration: sldeck-1 to sldeck-2

Migration runs inside `DeckBundleCodec` immediately after `DeckManifest.fromJson`, before
`Presentation.fromJson`, and is a pure JSON-to-JSON transform.

Trigger: `manifest.formatVersion == 'sldeck-1'`.

Steps:

1. `migratedFrom` is set to `'sldeck-1'`; `formatVersion` becomes `'sldeck-2'`.
2. Presentation gains `slideSize: {"w":1600,"h":900}` and `theme: null`.
3. Each slide gains `transition: {"ty":"none","ms":500}` and `phMap: {}`. Existing
   `morphTransition`/`morphDurationMs` are left untouched and continue to take precedence.
4. Each element gains `href: null`, `fx: {"k":"none"}`, `fill2: null`.
5. Each shape element gains `geom: {"k":"legacy","shapeType":<existing shapeType>}`.
   The existing `shapeType` key is retained so a `sldeck-1` reader still opens the file.
6. Each text element gains `runs: [{"t":<text>,"s":{…from flat keys…}}]`,
   `ps: {"al":<horizontalAlignment>,"lvl":0}`, `af: {"m":"none","fs":1.0,"lsr":1.0}`.
   The flat keys are retained.
7. No asset, animation, or keyframe rewriting is required; those schemas are unchanged.

Reverse compatibility: because every v2 writer also emits the legacy flat keys and retains
`shapeType`, a `sldeck-2` file opens in a `sldeck-1` reader with only the v2-only features missing.
A deck containing a `TableElement`, `ChartElement`, or `SmartArtElement` is the sole exception — a
`sldeck-1` reader throws on the unknown `type` value, which is why the save path warns when
`migratedFrom` is non-null and any v2-only element type is present.

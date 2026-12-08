# Draft — pptx-parity-overhaul

status: exploring → interview
intent: CLEAR (user owns product forks; brainstorm explicitly invited)
review_required: false (no explicit modifier; will offer at handoff)
classification: Architecture (multi-module, swarm-in-worktrees execution planned)
created: 2026-08-26

## Goal (user words condensed)
Make `slide` (Flutter presentation editor) a credible PowerPoint/OnlyOffice/Google Slides alternative:
1. PPTX compatibility — open AND save normal .pptx files, majority of real-world features.
2. App icon — designed asset that becomes launcher icon on every platform + favicon/web manifest.
3. Feature/UX/QoL/optimization sweep — new objects, animations, render optimization, memory discipline,
   real performance settings, working settings page; user grants freedom to propose.

## Verified repo state (evidence paths)
- Stack: Flutter, Dart ^3.11.5, 6 platforms, 73 dart files ~14.7k LOC, 15 tests.
- Deps: archive ^4.0.9 (zip!), media_kit(+video,+libs_linux), pdfrx/pdf/pdfium_dart, window_manager,
  file_selector, flex_color_picker. NO state-mgmt pkg, NO prefs pkg, NO flutter_launcher_icons. pubspec.yaml
- Data model (lib/document/models/): Element base = boundingBox[4] doubles on fixed 1600×900 stage px,
  rotation°, cornerRadius, opacity, fillColorHex/strokeColorHex/strokeWidth, name, anchorX/Y;
  types {text,image,video,audio,shape,pen,group} (core/constants/enums.dart).
- TextElement: ONE style for whole block — no rich runs, no bullets, no line spacing, no autofit
  (text_element.dart:4). ShapePainter supports circle/triangle/star/line/arrow/rect only
  (painters/shape_painter.dart:79) vs PPTX's 187 preset geometries.
- ImageElement: Image.file/network with BoxFit.fill (aspect DISTORTION), no cacheWidth/cacheHeight
  (element_content_view.dart:58-66). MediaElement: media_kit Player per view, disposed properly.
- Slide: bg hex, notes, ElementAnimation keyframes, morph transition (+links, durationMs). Presentation:
  NO slide-size field, NO themes/masters/layouts/placeholders/tables/charts anywhere in model.
- Serialization: .sldeck zip bundle via DeckBundleCodec + DeckManifest 'sldeck-1' (full|light modes,
  assets, fonts); DocumentStorage legacy plain JSON; RecentDecksStore; .bak fallback on load failure.
- Undo: EditorHistory toJson-snapshot w/ coalesce keys (editor_history.dart); _hasUnsavedChanges does
  full jsonEncode compare (editor_page.dart:92) — O(deck) per check, perf smell.
- PDF: export raster PNG pages via RepaintBoundary capture → pdf pkg (pdf_service.dart:19);
  import raster-first via pdfrx + text layer into notes (pdf_service.dart:47, pdf_segmentation_service).
- Playback (presentation_page.dart): single Ticker drives SlideTimeline + MorphEngine; laser pointer,
  black screen, presenter HUD; stage hardcoded AspectRatio 16/9 (line ~399).
- Settings page exists (settings_page.dart 354 lines) but only autosave/auto-key/save-mode;
  SettingsService stores JSON at ~/.slide/settings.json.
- Perf gaps found: editor_page.dart god-file (~2900 lines, 70 class/method decls), whole-page setState,
  zero per-element RepaintBoundary (only canvas snapshot capture :2820), images never downscaled on
  decode, Opacity widgets in morph path (saveLayer cost), thumbnails OK (Isolate.run home_page.dart:55).
- Icons: ALL stock Flutter defaults — android mipmaps, web/icons+manifest.json, macos AppIcon.appiconset,
  windows app_icon.ico. No custom brand asset exists.
- Git: branch feat/sx-premium-ui-keyframes clean except untracked .omo/.opencode (dirty_worktree risk: none).

## External research (librarian receipts)
### PPTX/OOXML
- No mature Dart PPTX lib; `open_xml` (rodydavis) closest but limited → build own OOXML layer over
  existing `archive` + `xml` packages (both idioms already proven in repo).
- Units: EMU 914400/inch, 12700/pt; rotation 1/60000°; alpha 1/1000 %. Slide size from p:sldSz.
- Must-have tier: sldSz/orientation, rich runs (a:r/rPr: sz,b,i,u,solidFill,latin,algn,lvl),
  bullets buChar/buNone, lnSpc, prstGeom (187 presets), custGeom freeform paths, p:pic blipFill +
  srcRect crop, solid/picture fills, tables (p:graphicFrame/a:tbl grid+rows+cells), z-order=document
  order, xfrm rot/flipH/flipV, alpha opacity, grpSp nested groups.
- Should-have: slideMasters/slideLayouts, placeholder inheritance chain (master→layout by type,
  layout→slide by idx), theme clrScheme/fontScheme, gradFill/pattFill, effectLst outerShdw, charts
  (graphicFrame→chartN.xml; fallback=render cached image), SmartArt via mc:Fallback picture,
  hyperlinks (hlinkClick r:id / ppaction), notesSlides, hf placeholders (dt/ftr/sldNum).
- Nice-to-have: p:timing animation tree, transitions, embedded media, OLE, sections, comments.
- Export: minimal valid package = [Content_Types].xml, _rels/.rels, ppt/presentation.xml (+rels,
  sldIdLst/sldSz), ppt/slides/slideN.xml (+_rels), ppt/theme/theme1.xml, ppt/slideLayouts/,
  ppt/slideMasters/, ppt/media/.
### Flutter perf (Flutter 3.47, Impeller default everywhere)
- shouldRepaint field-compare; painter-driven anims pass `repaint:` to super (skips widget rebuilds).
- RepaintBoundary around editor canvas + EACH thumbnail (GPU-cached layers); costs GPU mem — budget it.
- saveLayer avoidance: FadeTransition over Opacity; guard transparent overlays conditionally (~20%
  raster CPU win in cited case). Impeller lowers urgency, not eliminates.
- Panels: ListView.builder + itemExtent + tuned cacheExtent.
- TextPainter caching; autofit = binary search fontSize.
- Images: cacheWidth/cacheHeight/ResizeImage at decode; tune ImageCache maximumSizeBytes; dispose ui.Image.
- Heavy work: Isolate.run + TransferableTypedData (zip/XML parse off UI isolate).
- Shortcuts via Shortcuts/Actions; multi_window experimental (desktop_multi_window pkg if needed).
- State: fine-grained rebuilds via selectors/ChangeNotifier scoping; immutable models + copyWith undo.
- QA workflow: --profile + DevTools frame analysis; golden tests for painters.

## Components ledger (topology lock)
- C1 OOXML engine: pptx↔model read/write core (units, rels, theme, geometry mapping, fallbacks). NEW code.
- C2 Document model v2: runs, tables, new shapes, gradients/effects, slide size, themes; sldeck-2 migration.
- C3 Render & playback v2: paint new element kinds, aspect-correct images, transitions beyond morph,
  thumbnail pipeline upgrade.
- C4 Performance & memory program: repaint isolation, image pipeline, rebuild granularity, isolates,
  perf settings + FPS/memory HUD, editor_page decomposition.
- C5 Settings & shell UX: real settings page (general/appearance/performance/editing/files/shortcuts),
  menus, window mgmt polish.
- C6 Branding & icon: design icon asset, generate all platform icons + favicon/web manifest.
- Cross-cutting: swarm worktree batching + merge order defined in plan; interface contracts frozen first.

## Owner-decisions ANSWERED (2026-08-26)
- F1 fidelity: EDITABLE-MAXIMALIST — "not representable natively = missing feature; add it."
  → Native elements for everything: charts become a data-bound native chart element, SmartArt gets
  a native diagram element for top layouts (long tail converts to grouped editable shapes),
  WordArt/text effects native, full preset geometry set, tables, masters/layouts/themes/placeholders.
- F2 anims: FULL TIMING-TREE ROUND-TRIP — p:timing ↔ keyframe compiler in BOTH directions;
  slide transitions beyond morph (fade/wipe/push/cover/...) mapped too.
- F3 refactor: ADOPT RIVERPOD framework-wide — every widget migrates; god-file decomposed into
  providers/controllers. Merge risk acknowledged → contracts frozen first; migration sequenced
  BEFORE parallel feature waves.

## Owner-decisions pending (interview turn 2) — ALL ANSWERED 2026-08-26
- Q4 icon: MINIMAL FLAT GLYPH (Linear/Arc-style single-color geometric mark; slide rect + corner
  fold + cursor motif). SVG source → flutter_launcher_icons → all platforms + favicon.
- Q5 cadence: WAVE-BY-WAVE GATED MERGES into integration branch; QA gate per wave before merge.
- Q6 tests: TDD for engines (OOXML + model v2) w/ golden .pptx fixture round-trips; tests-after
  for UI waves; agent-executed QA evidence required per todo.

## Approval gate
Brief presented this turn. status: awaiting-approval — wait for explicit okay, then write plan.
Next workflow action after okay: write .omo/plans/pptx-parity-overhaul.md via scaffold, run Metis,
append todos per template, then handoff question (start now vs optional dual review).

## Adopted defaults (recorded, announce at approval)
- Desktop-first QA matrix (linux primary, windows/macos compile-tested); mobile/web stay building.
- .sldeck stays primary storage; PPTX is import/export bridge.
- Stage becomes per-deck size (default 16:9 1600×900 logical px; EMU↔px conversion at IO boundary).
- Coverage tiers for maximalist scope: Tier A = text runs/shapes(187)/tables/images/fills+effects/
  masters-layouts-themes-placeholders/hyperlinks/notes; Tier B = charts (bar,line,pie,doughnut,
  area,scatter data-bound element); Tier C = SmartArt top layouts native + long tail → grouped
  editable shapes conversion; WordArt via text effects. OLE/comments/sections = preserve-or-drop
  documented behavior.

## Approval gate
APPROVED by owner 2026-08-26 ("write the plan file with these changes") with amendments: hyperion-shaped
version archiving (binaries+version+changes+timestamp; local releases/ + releases.json, OCI optional),
linux-only archival builds (owner assumption CONFIRMED by deps evidence), windows-readiness doc only,
sldeck stays primary and is optimized to surpass PPTX.

## Review ledger
Plan written → .omo/plans/pptx-parity-overhaul.md (53 todos + F1-F9).
Metis subagent UNAVAILABLE this environment (4 attempts: beru haiku misconfig ×3, metis opus credits/
kimi routing ×3, one hung session) → adversarial SELF-REVIEW performed by Prometheus instead. Findings
folded into plan: dependency matrix added; .omo/qa committed-evidence policy; round-trip gates run on
integration post-merge; T4 fixtures script-generated-only + perf baseline capture moved to W0;
T5 atomic manifest writes + --hyperion-lint; T14 stock-hash capture first commit; T29 soffice demoted to
optional secondary evidence (reimport = mandatory gate); T41 adds --open CLI arg (unblocks F2);
T52/F5 baseline re-measured like-for-like. Structural checks pass: headers verbatim template order,
todos column-zero grammar 1..53, verifiers F1..F9.
Handoff delivered; execution starts via /start-work (worker session), never by planner.

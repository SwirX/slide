# Riverpod Migration Guide

Status: FROZEN (Wave 0). Pattern recipes for converting the `setState` codebase to Riverpod
without behaviour changes. Applied incrementally in T41 through T44.

The target is `lib/ui/pages/editor_page.dart`, a single `StatefulWidget` holding roughly forty
state fields and calling `setState` on the whole page for every mutation.

## Recipe 1 — StatefulWidget with setState to ConsumerWidget

Before:

```dart
class _EditorPageState extends State<EditorPage> {
  Presentation? _presentation;

  void _renameDeck(String title) {
    setState(() => _presentation!.title = title);
  }

  @override
  Widget build(BuildContext context) => Text(_presentation?.title ?? '');
}
```

After:

```dart
class EditorPage extends ConsumerWidget {
  const EditorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = ref.watch(AppProviders.deckController).presentation?.title;
    return Text(title ?? '');
  }
}
```

The mutation moves onto the controller. Nothing in the widget calls `setState`, so a title change
rebuilds only the widgets that watched the title.

## Recipe 2 — Widget that mutates but does not read

Use `ref.read` inside callbacks, never `ref.watch`. Watching inside a callback subscribes the
widget to changes it does not render, which is the main source of accidental full-page rebuilds.

```dart
onPressed: () => ref.read(AppProviders.historyController).undo(),
```

## Recipe 3 — Singleton service to provider

Before:

```dart
final SettingsService _settings = SettingsService.instance;
```

After:

```dart
final settings = ref.watch(AppProviders.settingsController).service;
```

The singleton stays in place during migration; the provider wraps it. Tests override the provider
instead of reaching into the singleton, which removes the cross-test state leakage the current
suite works around.

## Recipe 4 — StatefulWidget that must keep local state

Animation controllers, focus nodes, text editing controllers, and tickers stay local. Use
`ConsumerStatefulWidget` plus `ConsumerState`, which gives `ref` on the state object:

```dart
class CanvasSurface extends ConsumerStatefulWidget {
  const CanvasSurface({super.key});

  @override
  ConsumerState<CanvasSurface> createState() => _CanvasSurfaceState();
}

class _CanvasSurfaceState extends ConsumerState<CanvasSurface> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slide = ref.watch(AppProviders.deckController).currentSlide;
    return Focus(focusNode: _focusNode, child: SlideView(slide: slide));
  }
}
```

Rule: ephemeral UI state that dies with the widget stays in `State`. Anything the inspector, the
timeline, or autosave needs to see moves to a provider.

## Recipe 5 — Coalescing a drag gesture into one undo entry

A drag currently calls `setState` per pointer move and pushes history per move. With Riverpod:

```dart
onPanStart: (_) => ref.read(AppProviders.historyController)
    .beginTransaction('move element'),
onPanUpdate: (details) => ref.read(AppProviders.deckController)
    .upsertElement(moved),
onPanEnd: (_) => ref.read(AppProviders.historyController).commitTransaction(),
```

`beginTransaction` snapshots once. Intermediate `upsertElement` calls notify listeners for repaint
but do not push history. `commitTransaction` seals the single entry.

## Recipe 6 — Killing the full-deck dirty check

`editor_page.dart:92` computes `_hasUnsavedChanges` by `jsonEncode`-ing the entire deck and
comparing strings on every build. `DeckController.hasUnsavedChanges` replaces it with a boolean
flipped by the mutation methods and cleared by `markSaved`, so the cost stops scaling with deck
size.

## Recipe 7 — Selecting narrowly

Watching a whole controller rebuilds on any change. Watch the field:

```dart
// rebuilds when any deck field changes
final deck = ref.watch(AppProviders.deckController);

// rebuilds only when the slide count changes
final slideCount = ref.watch(
  AppProviders.deckController.select((c) => c.presentation?.slides.length ?? 0),
);
```

Every panel in the editor uses `select` for its own slice. This is what makes the decomposition
worth doing: the inspector stops repainting when the timeline scrubs.

## Migration order (T41 to T44)

1. Install root `ProviderScope` and the provider skeleton. No widget changes. (T2, done)
2. Implement `DeckController` and `SelectionController`; convert `editor_page.dart` to read the
   deck through them while keeping every existing widget a child of the same page. (T41)
3. Implement `HistoryController` with transactions; remove the `jsonEncode` dirty check. (T42)
4. Split the page into feature widgets that watch their own slices. (T42)
5. Implement `PlaybackController`; convert the timeline and presentation view. (T43)
6. Convert remaining panels and pages. (T44)

Each step ends with `flutter analyze` clean and the full test suite green before the next begins.

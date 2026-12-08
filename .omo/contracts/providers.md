# Provider Registry — frozen contract

Status: FROZEN (Wave 0). Adding a provider is allowed; renaming or removing one requires a
re-freeze note in `.omo/notepads/pptx-parity-overhaul/`.

Source of truth: `lib/di/providers.dart`. Every provider is a static field on `AppProviders` so a
grep for `AppProviders.` finds every consumer.

## Providers

| Provider | Type | Owns | Implemented by |
|---|---|---|---|
| `AppProviders.settingsController` | `Provider<SettingsController>` | persisted preferences | T16 |
| `AppProviders.deckController` | `Provider<DeckController>` | loaded deck, slide and element mutations, dirty flag | T41 |
| `AppProviders.selectionController` | `Provider<SelectionController>` | canvas and inspector selection | T41 |
| `AppProviders.historyController` | `Provider<HistoryController>` | undo and redo stack, gesture transactions | T42 |
| `AppProviders.playbackController` | `Provider<PlaybackController>` | timeline transport and presentation mode | T43 |

Until the implementing todo lands, each provider throws `UnimplementedError` with the owning todo
id in the message. Reading one before its wave is therefore a loud failure, not a silent default.

## Separation rules

1. Selection is not deck state. Selecting an element must never create an undo entry, so
   `SelectionController` is a separate provider rather than a field on `DeckController`.
2. History observes the deck; the deck does not know about history. `HistoryController` takes
   snapshots through `DeckController`'s public surface only.
3. A gesture that emits many frames wraps its mutations in
   `beginTransaction` / `commitTransaction` so the undo stack gets one entry.
   `abortTransaction` exists for gestures cancelled with Escape.
4. `SettingsController.service` exposes the concrete `SettingsService` during migration. It is
   removed in T16 once every call site reads through the controller methods.

## Override points for tests

Widget tests override providers at the `ProviderScope`:

```dart
ProviderScope(
  overrides: [
    AppProviders.settingsController.overrideWithValue(FakeSettingsController()),
    AppProviders.deckController.overrideWithValue(FakeDeckController()),
  ],
  child: const App(),
)
```

The existing 15 tests do not touch providers and must keep passing without overrides, which is why
`lib/main.dart` is the only file that installs the root `ProviderScope`.

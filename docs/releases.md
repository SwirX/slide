# Releases

Every release is cut by `tool/release.dart`, recorded in
`releases/releases.json`, and optionally published to the
[hyperion](https://hyperion.alibks.dev) store by `scripts/push-hyperion.sh`.

Only linux-x64 artifacts are produced. `media_kit_libs_linux` is the sole
native media backend declared in `pubspec.yaml`, and the services reach for
`dart:io` and `Platform.environment['HOME']` freely, so linux is the only target
that builds today. See `docs/windows-roadmap.md` for the Windows path.

## Cutting a release

```bash
dart run tool/release.dart cut \
  --version 1.2.0 \
  --changes "Imports PowerPoint decks." "Adds a table element."
```

That performs, in order:

1. Validates the version as semver and rejects it if it does not advance past
   the newest recorded release.
2. Rewrites `version:` in `pubspec.yaml`, incrementing the `+build` suffix.
3. Runs `flutter build linux --release`. Pass `--skip-build` to reuse the
   existing bundle.
4. Packs `build/linux/x64/release/bundle` into
   `releases/v<version>/slide-<version>-linux-x64.tar.gz`. Entries are sorted
   and prefixed with `slide-<version>/`, so extracting does not scatter files
   and two packs of the same tree produce identical bytes.
5. Computes sha256 and the byte size.
6. Appends the release to `releases/releases.json` through a temp file and a
   rename, so an interrupted cut cannot truncate the manifest.
7. Prepends a section to `CHANGELOG.md`.

`--dry-run` prints the plan and writes nothing.

## Verifying the archive

```bash
dart run tool/release.dart verify --hyperion-lint
```

Checks, reporting every problem rather than stopping at the first:

| Check | Failure |
|---|---|
| Manifest parses | exit 2, nothing verified |
| `release_date` strictly increases | exit 3 |
| No duplicate `platform/version` | exit 3 |
| Every `version` is semver | exit 3 |
| Every artifact path exists | exit 3 |
| Recorded size matches the file | exit 3 |
| Recomputed sha256 matches | exit 3 |
| Changelog non-empty, no blank entries | exit 3 |
| Changelog entries carry no bullet prefix | exit 3 |

`--hyperion-lint` adds:

| Check | Reason |
|---|---|
| Release fields match hyperion's document exactly | a drifted field name is rejected at upload |
| `platform` is inside hyperion's enum | same |
| Download fields are `label`, `size_bytes`, `checksum_sha256` (plus local-only `path`) | same |
| Artifact under 30 MB | hyperion's storage bucket ceiling |
| Windows labels inside `installer`/`portable`/`zip` | advisory note, not a failure |

## Listing

```bash
dart run tool/release.dart list
```

## Manifest shape

`releases/releases.json` is field-for-field the hyperion release document, with
one addition: each download carries a repository-relative `path`. The push
script strips `path` and substitutes the `url` hyperion returns from the upload
endpoint, so the local manifest is self-contained while the published document
stays exactly what hyperion expects.

```json
{
  "schema": "slide-releases-1",
  "releases": [
    {
      "app_id": "slide",
      "platform": "linux",
      "version": "1.1.0",
      "release_date": "2026-08-28T23:59:42.223724Z",
      "min_sdk": null,
      "min_os": "Ubuntu 22.04",
      "changelog": ["Wave 0 contracts, harness and release tooling."],
      "downloads": [
        {
          "label": "portable",
          "path": "releases/v1.1.0/slide-1.1.0-linux-x64.tar.gz",
          "size_bytes": 24921227,
          "checksum_sha256": "2235eefd…"
        }
      ]
    }
  ]
}
```

## Publishing to hyperion

Manual only. Nothing in CI touches the network.

```bash
export HYPERION_ADMIN_TOKEN=…
scripts/push-hyperion.sh --version 1.1.0          # prints the plan
scripts/push-hyperion.sh --version 1.1.0 --yes    # performs the requests
```

The script runs `verify --hyperion-lint` first and refuses to continue if it
fails, so a manifest hyperion would reject never reaches the network. Add
`--create-app` on the first publish to register the app before the release.

Artifacts are currently 23.8 MB, inside hyperion's 30 MB bucket limit but not by
much. If a future build crosses it, the options are stripping the bundled media
libraries into a separate download or hosting the tarball elsewhere and
recording an external URL.

## Version cadence

One version per merged wave, per the plan:

| Version | Cut after |
|---|---|
| 1.1.0 | Wave 0 (contracts, harness, release tooling) |
| 1.2.0 | Wave 1 (model v2, branding, settings) |
| 1.3.0 | Wave 2 (OOXML import, export, render v2) |
| 1.4.0 | Wave 3 (performance, Riverpod migration) |
| 2.0.0 | Wave 5 (features, UX, docs) |

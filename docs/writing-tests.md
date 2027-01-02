# Writing tests

Tests are stored flat (no category folders):

- Compiled SWF: `src/tests/<name>.swf`
- Test settings & recordings: `tests/<name>/`
- AS3 source & build script: `test_sources/<name>/`

Every test is classified using lowercase feature **tags** in `tests/<name>/settings.json`.

## 1. Create a new AS3 test with `scripts/new_test.py`

Use `scripts/new_test.py` to scaffold a new AS3 test from the shared `framework.GridTestBase`
class (`test_sources/framework/GridTestBase.as`) and compile it with Apache Flex `mxmlc`:

```bash
python3 scripts/new_test.py MyNewTest --tags shapes,stage_rendering --as 3
```

This creates:

- `test_sources/<name>/<name>.as` — extends `framework.GridTestBase` with visual grid panels
  (`initGrid`, `addPanel`, `makeGrid`, `mark`, `outline`, `labelAt`) and headless trace checks
  (`check`, `checkEqual`, `finish`).
- `test_sources/<name>/build.sh` — compiles with Apache Flex SDK 4.16.1 `mxmlc` (putting
  `test_sources/` on `-source-path` so `framework.GridTestBase` resolves) to
  `src/tests/<name>.swf`. Keep `-omit-trace-statements=false` so `trace()` output is preserved.
  It always passes `-default-size <width> <height>` so the SWF stage matches the test content.
  Without it (and without a `[SWF(width=..., height=...)]` metadata tag) `mxmlc` falls back to
  500x375, which clips any test laid out for a larger stage.

- `tests/<name>/settings.json` — defaults to `onlyTraces: false`, `snapShotFrames: 2`,
  `stopRecAfterFrame: 3`, and the requested `tags`.

Stage size: the generated `.as` declares `[SWF(width="550", height="400", ...)]` and lays out a
550x400 grid, and `build.sh` passes `-default-size 550 400`. Pass `--width` / `--height` to
`scripts/new_test.py` when the test content needs a different stage; both the `[SWF]` tag and
`-default-size` are written from those values. When you change the layout of a test later, keep
`-default-size` (and `[SWF]`, if present) in sync so every panel stays inside the stage.

Options: `--no-build` skips compilation, `--force` overwrites an existing test, `--json` outputs
a machine-readable summary.

Use the Python SWF tag writer only when a test requires timeline content that `mxmlc` cannot
produce.

## 2. Tags

Every test must have explicit `tags` in `tests/<name>/settings.json`:

```json
{
	"onlyTraces": false,
	"snapShotFrames": 2,
	"stopRecAfterFrame": 3,
	"tags": ["shapes", "stage_rendering"]
}
```

Tags are lowercase slugs (`a-z`, `0-9`, `_`, `-`), describing the features or subsystems tested
(for example `shapes`, `lines`, `text_fields`, `display_list`, `order_of_execution`,
`timeline_playhead`, `mouse_touch_handling`, `ui_components`, `bitmaps`, `pixel_matching`,
`stage_rendering`, `bitmapdata_draw`).

Both the status UI and the authoring UI search by test name and tags. Separate terms with spaces;
a test must match every term. Plain words match a case-insensitive substring of the test name or id.
A term starting with `#` filters by tag only when the text after `#` exactly matches an existing
tag, ignoring case. For example, `#shapes simple` finds tests tagged `shapes` whose name contains
`simple`. If `#shap` is not an existing tag, it searches test names and ids for `shap`.
While typing, the search box suggests matching tags; choose one to filter by that tag.
A bare `#` does not filter. Selected tag chips in the filter bar are combined with the search.

## 3. Baseline selection and re-recording

- **Overwrite on re-record:** Re-recording overwrites the existing recording folder for that player
  (at most one `FP_*` and one `AwayFL_*` folder per test; existing names such as `FP_0`, `FP_1`,
  `AwayFL_0`, `AwayFL_1` are reused and cleared before writing). Stale `testData.json` and
  snapshots are removed and never fabricated on save.
- **Single active baseline:** Each test has one active baseline used by the viewer, Jest
  (`yarn test`), and `build-gh-pages.js`:
  1. `settings.baseline` if set and present (for example `"AwayFL_0"` for blur/AA cases).
  2. Otherwise the most recently recorded folder, `FP_*` or `AwayFL_*` (by the `date` in
     `recordetData.json`, or its file time if the date cannot be parsed).
- **Newest recording is the baseline:** Recording with either player sets `settings.baseline` in
  `tests/<name>/settings.json` to the folder just recorded. A new AwayFL recording therefore
  replaces an FP baseline, and a new FP recording replaces an AwayFL baseline. The other player's
  folder is kept; only the active choice changes.

## 4. Record and verify

Record with Flash Player ([recording with Flash Player](recording-flashplayer.md), default ground
truth) or AwayFL ([recording with AwayFL](recording-awayfl.md)).

```bash
rm -rf bin && yarn build:dev
yarn test -t "<name>"
yarn build:pages
```

## 5. Viewer HTTP endpoints (Authoring UI contract)

`server.js` exposes these endpoints for the authoring UI:

### `POST /createTest`
Creates a new AS3 test via `scripts/new_test.py` and compiles it with `mxmlc`.
- Request JSON: `{ "name": "MyTest", "tags": ["shapes"], "asVersion": 3, "build": true, "force": false }`
- `200`: `{ "ok": true, "swf": "MyTest", "sourcePath": "test_sources/MyTest/MyTest.as", "buildScript": "test_sources/MyTest/build.sh", "swfPath": "src/tests/MyTest.swf", "built": true, "compilerOutput": "...", "settings": { ... } }`
- `400`: validation error `{ "ok": false, "error": "..." }`
- `500`: build failure `{ "ok": false, "error": "mxmlc build failed ...", "swf": "MyTest", "sourcePath": "...", "compilerOutput": "<full mxmlc stdout+stderr>" }`

### `GET /source?swf=<name>[&file=<filename>]`
Lists and reads editable `.as` source files in `test_sources/<name>/`.
- `200`: `{ "ok": true, "swf": "<name>", "files": [{ "name": "<name>.as", "path": "test_sources/<name>/<name>.as" }], "mainFile": "<name>.as", "file": "<name>.as", "content": "...", "hasBuildScript": true }`
- `404`: no editable AS3 source found.

### `POST /saveSource`
Saves edited AS3 source back to `test_sources/<swf>/<file>` or the single-file source `test_sources/<swf>.as`.
- Request JSON: `{ "swf": "<name>", "file": "<name>.as", "content": "..." }` (`file` defaults to `<swf>.as`)
- `200`: `{ "ok": true, "swf": "<name>", "file": "<name>.as", "path": "test_sources/<name>/<name>.as" }`

### `POST /buildTest`
Runs `test_sources/<swf>/build.sh` (`mxmlc`). The SWF is written to `src/tests/<swf>.swf`; `yarn start` (`vite build --watch`) watches `src/tests/` and copies it to `bin/tests/` automatically.
- Request JSON: `{ "swf": "<name>" }`
- `200`: `{ "ok": true, "swf": "<name>", "swfPath": "src/tests/<name>.swf", "output": "..." }`
- `500`: `{ "ok": false, "error": "Build failed (exit N)", "swf": "<name>", "output": "<full compiler stdout+stderr>" }`

### `POST /addSwf`
Uploads an existing compiled SWF (separate from `/createTest`).
- Request JSON: `{ "name": "<name>", "dataBase64": "...", "tags": ["..."] }`
- `200`: `{ "ok": true, "swf": "<name>", "path": "src/tests/<name>.swf" }`

### `POST /saveSettings`
Saves `tests/<swf>/settings.json` (including `tags` and optional `baseline`).
- Request JSON: `{ "swf": "<name>", "settings": { ... } }`
- `200`: `{ "ok": true, "swf": "<name>", "settings": { ... }, "activeBaseline": "FP_0" | "AwayFL_0" | null }`

### `GET /getSettings?swf=<name>[&test=<recording>|active]`
- Without `test`: returns merged recording settings for `<name>`.
- With `test=active` (or `test=baseline`): resolves and returns the active baseline's `recordetData.json`.
- With `test=<recording>`: returns `tests/<name>/<recording>/recordetData.json`.

# Writing tests

## 1. Choose a category

Categories are folders under `src/tests/` and `tests/`. Name them after the **feature or
subsystem** being tested, not after a project or client (not `satprof`), and avoid vague
catch-alls such as `basics`.

- Good: `filters`, `timeline_playhead`, `mouse_touch_handling`, `shapes`, `lines`, `bitmaps`,
  `blendmodes`, `order_of_execution`, `display_list`, `text_fields`.
- Too broad: `graphics`.
- Too narrow: a category that would only ever hold one or two tests.

Existing `satprof/` and `basics/` folders stay where they are for now.

## 2. Tags (optional)

A test can belong to several topics through `tags` in `tests/<category>/<name>/settings.json`:

```json
{
	"onlyTraces": true,
	"snapShotFrames": 0,
	"stopRecAfterFrame": 10,
	"tags": ["shapes", "lines", "text"]
}
```

Tags are lowercase slugs (`a-z`, `0-9`, `_`, `-`). The status bundle uses `settings.tags` when
it is present and non-empty; otherwise the test gets the tag of its category. The category is not
added automatically to explicit tags.

## 3. Write and build the SWF

Put AS3 sources in `test_sources/<category>/<name>/` with a `build.sh`. Compile with mxmlc from
Apache Flex SDK 4.16.1 (use the Python SWF tag writer only for timeline content mxmlc cannot produce).

```bash
cd test_sources/shapes/GridTrace
FLEX_HOME=/path/to/apache-flex-sdk-4.16.1-bin ./build.sh
```

`build.sh` writes `src/tests/<category>/<name>.swf`. Keep `-omit-trace-statements=false`:
the SDK's flex-config strips `trace()` calls otherwise, and the recording would be empty.
Set `PLAYERGLOBAL_HOME=$FLEX_HOME/frameworks/libs/player`.

Make the SWF trace what it checks (values, order of events, properties), and end in a stable state.

## 4. Record the baseline

Record with AwayFL ([recording with AwayFL](recording-awayfl.md)) or Flash Player
([recording with Flash Player](recording-flashplayer.md)).

## 5. Verify

```bash
rm -rf bin && yarn build:dev
yarn test -t "<category>/<name>"
```

The new test should pass against its own recording. Then export the status bundle with
`yarn build:pages` and check `dist-pages/data/manifest.json`.

## Sample tests

| test | tags | checks |
| --- | --- | --- |
| `shapes/GridTrace` | `shapes`, `lines`, `text` | 4x3 grid of coloured cells drawn with the graphics API, labels, traces each cell and `grid done: 12 cells` |
| `display_list/ChildOrder` | `display_list` | child order after `addChild`, `addChildAt`, `swapChildren`, `removeChild` |
| `text_fields/TextFields` | `text_fields`, `text` | TextField properties after setting and appending text |

## Adding SWFs and settings from the authoring UI

- `POST /addSwf` `{category, name, dataBase64, tags?}` writes `src/tests/<category>/<name>.swf`.
  With `tags`, they are saved to `tests/<category>/<name>/settings.json`.
- `POST /saveSettings` `{swf: "<category>/<name>", settings: {...}}` writes
  `tests/<category>/<name>/settings.json`, including `settings.tags`.

Both reject unsafe path segments and invalid tags with HTTP 400.

# Recording with AwayFL (recordAway)

recordAway records the baseline in the AwayFL test player, no Flash Player needed.

## Steps

1. Put the SWF at `src/tests/<name>.swf`.
2. Optional: create `tests/<name>/settings.json` (see below). Without it the defaults
   from `viewer.config.json` apply: `{"onlyTraces":true,"snapShotFrames":0,"stopRecAfterFrame":10}`.
3. `yarn build:dev` (rebuild after adding or changing a SWF; `bin/tests` is a copy of `src/tests`).
4. `yarn viewer`, then open the authoring UI at http://localhost:8080/ and press record (AwayFL)
   for the test. Or open
   `http://localhost:8080/bin/index.html?swf=<name>&port=8080` directly.
5. Recording stops after `stopRecAfterFrame` frames and saves automatically. With
   `stopRecAfterFrame: 0` it runs until you press **Ctrl+E**.
6. The baseline is saved as `tests/<name>/AwayFL_0/recordetData.json` (re-recording overwrites the existing `AwayFL_*` folder)
   (plus `recordetSnapshot_*.png` for snapshots).
7. Check it: `yarn test -t "<name>"`.

## Settings

| key | meaning |
| --- | --- |
| `onlyTraces` | record only `trace()` output (no snapshots or input) |
| `snapShotFrames` | take a snapshot every N frames (0 = off) |
| `stopRecAfterFrame` | stop and save after this frame (0 = until Ctrl+E) |
| `recordInput`, `recordMouseMove` | record mouse input for replay |
| `snapShotOnMouseDown`, `snapShotOnMouseUP` | snapshot on mouse down / up |
| `tags` | optional list of lowercase tags, see [writing tests](writing-tests.md) |

The authoring UI can save settings with `POST /saveSettings`
(`{swf: "<name>", settings: {...}}`).

## Known issues

- **Snapshots fail in swf-loader.** With `onlyTraces: false` and snapshots enabled, recording
  throws `Cannot read properties of null (reading 'pushRenderTargetConfig')` in
  `AVMStage.snapshot` → `BitmapImage2D.setPixel32` → `fillRect`, because the snapshot bitmap has
  no stage. The recording is never saved. Seen with `SimpleShapesBasics`, `snapShotFrames: 1`.
- **Input replay fails in swf-loader.** Tests with recorded input throw
  `Cannot read properties of null (reading 'id')` in `AVMTestHandler.dispatchEvents` →
  `MouseManager.getInstance(null)`, so they time out.

Both runtime errors are in swf-loader and are not fixed in the test suite.

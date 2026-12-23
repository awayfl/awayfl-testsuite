# AwayFL TestSuite

Regression test suite for the AwayFL Flash Player emulator. Each test is a SWF plus a recorded
baseline (`recordetData.json`: traces, snapshots and input). A test run replays the SWF in AwayFL
and compares the result with the baseline.

## Layout

| path | contents |
| --- | --- |
| `src/tests/<category>/<name>.swf` | test SWFs |
| `test_sources/<category>/<name>/` | AS3 sources and `build.sh` for SWFs built with mxmlc |
| `tests/<category>/<name>/settings.json` | recording settings and optional `tags` |
| `tests/<category>/<name>/AwayFL_N/` or `FP_N/` | recorded baseline (`recordetData.json`, `recordetSnapshot_*.png`) and last result (`testData.json`) |
| `bin/` | built test player (`bin/index.html?swf=<category>/<name>`) |
| `ui/` | React status UI (`yarn build:status`) and authoring UI (`yarn build:author`) |
| `scripts/build-gh-pages.js` | builds the static status bundle in `dist-pages/` |

## Quick start

```bash
yarn install
yarn build:dev          # builds bin/
yarn test               # headless Jest + Puppeteer (starts the viewer on port 8080)
yarn build:author       # build the authoring UI
yarn viewer             # viewer + authoring UI at http://localhost:8080/
yarn test:clean         # delete testData.json / testSnapshot_*.png / screenshotDiff_*.png
yarn build:pages        # static status bundle in dist-pages/
```

Set `HEADLESS=false` to watch the browser during `yarn test`.

Recording with Flash Player needs the Flash Player debug projector. See [Recording with Flash Player](docs/recording-flashplayer.md) to set its location.

## Documentation

- [Running tests](docs/running-tests.md)
- [Recording with AwayFL (recordAway)](docs/recording-awayfl.md)
- [Recording with Flash Player (recordFP)](docs/recording-flashplayer.md)
- [Writing tests](docs/writing-tests.md): categories, tags, building SWFs, adding a test
- [GitHub Pages and CI](docs/gh-pages-and-ci.md): static bundle, manifest schema, module-update trigger

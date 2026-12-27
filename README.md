# AwayFL TestSuite

Regression test suite for the AwayFL Flash Player emulator. Each test is a SWF plus a recorded
baseline (`recordetData.json`: traces, snapshots and input). A test run replays the SWF in AwayFL
and compares the result with the baseline.

## Layout

| path | contents |
| --- | --- |
| `src/tests/<name>.swf` | test SWFs |
| `test_sources/<name>/` | AS3 sources and `build.sh` for SWFs built with mxmlc |
| `tests/<name>/settings.json` | recording settings and optional `tags` |
| `tests/<name>/AwayFL_N/` or `FP_N/` | recorded baseline (`recordetData.json`, `recordetSnapshot_*.png`) and last result (`testData.json`) |
| `bin/` | built test player (`bin/index.html?swf=<name>`); test SWFs are copied to `bin/tests/` |
| `ui/` | React status UI (`yarn build:status`) and authoring UI (`yarn build:author`) |
| `scripts/build-gh-pages.js` | builds the static status bundle in `dist-pages/` |

## Quick start

```bash
yarn install
yarn start              # watch-builds the player (bin/) and authoring UI with Vite, viewer at http://localhost:8080/
yarn build:dev          # builds bin/ (dev)
yarn test               # headless Jest + Puppeteer (starts the viewer on port 8080)
yarn build:author       # build the authoring UI
yarn server             # viewer + authoring UI at http://localhost:8080/
yarn test:clean         # delete testData.json / testSnapshot_*.png / screenshotDiff_*.png
yarn build:pages        # static status bundle in dist-pages/
```

Set `HEADLESS=false` to watch the browser during `yarn test`.

Recording with Flash Player needs the Flash Player debug projector. See [Recording with Flash Player](docs/recording-flashplayer.md) to set its location.

## Documentation

- [Running tests](docs/running-tests.md)
- [Recording with AwayFL (recordAway)](docs/recording-awayfl.md)
- [Recording with Flash Player (recordFP)](docs/recording-flashplayer.md)
- [Writing tests](docs/writing-tests.md): tags, building SWFs, adding a test
- [GitHub Pages and CI](docs/gh-pages-and-ci.md): static bundle, manifest schema, module-update trigger

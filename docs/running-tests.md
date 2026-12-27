# Running tests

## Headless (Jest + Puppeteer)

```bash
yarn install
yarn test:clean     # optional: remove results of earlier runs
yarn test
```

`yarn test` first builds `bin/` (the `pretest` script), then Jest starts `viewer.js`
(port 8080) and opens each test's active baseline in headless Chrome. Each test loads
`bin/index.html?swf=<name>&test=<baseline>&port=8080`, replays the SWF and uploads its result
as `tests/<name>/<baseline>/testData.json`. The server compares it with `recordetData.json`.

- `HEADLESS=false yarn test` shows the browser.
- Run a subset by test name: `yarn test -t "GridTrace"` (Jest 30 has no `--testPathPattern`).
- Write machine-readable results: `yarn test --json --outputFile=jest-results.json`.
  `scripts/build-gh-pages.js --jest-results jest-results.json` uses them to mark timeouts and crashes as `error`.
- On Linux, Chrome runs with `--no-sandbox` and software WebGL (SwiftShader), see `jest-puppeteer.config.js`.

If port 8080 is already used, jest-puppeteer reuses that server (`usedPortAction: 'ignore'`).
Make sure it serves this checkout, otherwise new SWFs are missing and tests time out.

## React UIs

The status UI (static, for GitHub Pages) and the authoring UI (talks to `viewer.js`) live in `ui/`
and are built from the root package:

```bash
yarn install
yarn build:status       # ui/dist-status/ (copied into dist-pages/ by yarn build:pages)
yarn build:author       # ui/dist-author/ (served by the viewer at /author/)
yarn build:ui           # both
yarn typecheck:ui       # TypeScript check of ui/
yarn server:status      # Vite dev server for the status UI on port 5173
yarn server:author      # Vite dev server for the authoring UI on port 5174
yarn export:sample      # sample data/manifest.json in ui/public/data/ for the status dev server
```

To use the authoring UI, run `yarn start` (watch-builds the player and the authoring UI, then starts the viewer), or `yarn build:author`, then `yarn build:dev` and `yarn viewer`, and
open http://localhost:8080/ . `/` redirects to `/author/`, which shows the test tree, lets you
record and run tests, and shows recorded vs. tested traces. If the authoring UI has not been built,
`/` returns "Authoring UI not built. Run `yarn build:author`."

The UIs use React 18. `typecheck:ui` runs TypeScript 5, installed as the alias `typescript5`,
because the root TypeScript 4.9 cannot read `ui/tsconfig.json`.

## Ports

`viewer.config.json` sets `port` (8080) and `jestPath` (`8080/bin/`),
which tells the browser where the player is served.
The `PORT` environment variable overrides the port, for example `PORT=8161 node viewer.js`.
`/all` then reports that port, and the authoring UI at `/author/` connects to it.

## Current known failures

- Snapshot tests (`SimpleShapesBasics`) and tests with recorded input
  (`SimpleInteracticion_*`, `HelloWorld_Timeline_*`) time out because of runtime
  errors in swf-loader (see [recording with AwayFL](recording-awayfl.md)).
- Several `order_of_execution`, `ui_components`, `loader_info`, `text_fields`, and `timers` tests differ from their 2020 Flash Player baselines.

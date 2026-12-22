# Running tests

## Headless (Jest + Puppeteer)

```bash
yarn install
yarn test:clean     # optional: remove results of earlier runs
yarn test
```

`yarn test` first builds `bin/` (the `pretest` script), then Jest starts `TestServer.js`
(port 1111, WebSocket 1112) and opens every recorded test in headless Chrome. Each test loads
`bin/index.html?swf=<category>/<name>&test=<id>&port=1111`, replays the SWF and uploads its result
as `tests/<category>/<name>/<id>/testData.json`. The server compares it with `recordetData.json`.

- `HEADLESS=false yarn test` shows the browser.
- Run a subset by test name: `yarn test -t "/tests/shapes/"` (Jest 30 has no `--testPathPattern`).
- Write machine-readable results: `yarn test --json --outputFile=jest-results.json`.
  `scripts/build-gh-pages.js --jest-results jest-results.json` uses them to mark timeouts and crashes as `error`.
- On Linux, Chrome runs with `--no-sandbox` and software WebGL (SwiftShader), see `jest-puppeteer.config.js`.

If port 1111 is already used, jest-puppeteer reuses that server (`usedPortAction: 'ignore'`).
Make sure it serves this checkout, otherwise new SWFs are missing and tests time out.

## Legacy UI

```bash
yarn build:dev
yarn testServer
```

Open http://localhost:1111/ . It shows the test tree, lets you record and run tests, and shows
recorded vs. tested traces. If a local authoring UI build exists in `ui/dist-author/`, `/` redirects
to `/author/` instead.

## New React UIs

The status UI (static, for GitHub Pages) and the authoring UI (talks to `TestServer.js`) live in `ui/`
and are built from the root package:

```bash
yarn install
yarn build:status       # ui/dist-status/ (copied into dist-pages/ by yarn build:pages)
yarn build:author       # ui/dist-author/ (served by TestServer at /author/)
yarn build:ui           # both
yarn typecheck:ui       # TypeScript check of ui/
yarn server:status      # Vite dev server for the status UI on port 5173
yarn server:author      # Vite dev server for the authoring UI on port 5174
yarn export:sample      # sample data/manifest.json in ui/public/data/ for the status dev server
```

The new UIs use React 18, installed alongside the legacy UI's React 16 as the aliases `react18` and
`react-dom18` (Vite maps `react` to them for `ui/` only). `typecheck:ui` runs TypeScript 5, installed
as the alias `typescript5`, because the root TypeScript 4.9 cannot read `ui/tsconfig.json`.

## Ports

`TestServerConfig.json` sets `port` (1111), `port_ws` (1112) and `jestPath` (`1111/bin/`),
which tells the browser where the player is served.

## Current known failures

- Snapshot tests (`basics/SimpleShapes`) and tests with recorded input
  (`basics/SimpleInteracticion_*`, `basics/HelloWorld_Timeline_*`) time out because of runtime
  errors in swf-loader (see [recording with AwayFL](recording-awayfl.md)).
- Several `order_of_execution` and `satprof` tests differ from their 2020 Flash Player baselines.

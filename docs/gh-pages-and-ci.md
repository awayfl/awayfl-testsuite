# GitHub Pages and CI

## Static status bundle

```bash
yarn build:dev
yarn test:clean
yarn test --json --outputFile=jest-results.json || true
yarn build:pages -- --jest-results jest-results.json
```

`yarn build:pages` runs `scripts/build-gh-pages.js` and writes `dist-pages/`:

```
dist-pages/
  index.html                      ui/dist-status/ if built, otherwise a fallback page reading data/manifest.json
  assets/...                      files of ui/dist-status/
  data/manifest.json
  data/tests/<swf>/<test>.json
  data/tests/<swf>/<test>/{recordetSnapshot_N,testSnapshot_N,screenshotDiff_N}.png
  player/                         copy of bin/
  .nojekyll
```

All paths are relative, so the bundle works under `/awayfl-testsuite/`.
Options:

- `--jest-results <file>`: tests that timed out or crashed in Jest become `error` instead of
  reusing a stale `testData.json`.
- `--clean`: delete `testData.json`, `testSnapshot_*.png` and `screenshotDiff_*.png` of all tests
  (run before the tests).

Preview links are `player/index.html?swf=<swf>` without a `port` parameter, so the
player just plays the SWF.

## Manifest (`schemaVersion: 1`)

- `generatedAt`: ISO UTC time.
- `run`: `{id, url?, branch, commit, trigger, durationMs, packages}`.
- `summary`: `{total, passed, failed, error, untested, swfs, byCategory, byAsVersion, byTag}`.
- `categories`: `[{path, name, counts}]`; `tags`: `[{name, counts}]`.
- `swfs`: `[{id, name, category, tags, swf, swfBytes?, meta, settings, tests, preview, counts}]`.
  `meta` is `{asVersion, swfVersion, frameRate, width, height, source}`, read from the SWF header
  (`source: "swfHeader"`), falling back to the recorded `swfInfos`.
- `tests`: `[{id, swfId, name, category, tags, recordedWith, status, message?, asVersion, onlyTraces,
  frames: {recorded, tested}, snapshots: {total, failed}, recordedAt?, testedAt?, durationMs?, detail, preview}]`.
  `status` is `passed`, `failed`, `error` or `untested`; `recordedWith` is `awayfl` or `flashplayer`.
- `player`: `{url: "player/index.html"}`.

Detail files contain `{schemaVersion, id, swfId, status, message?, settings, recorded, tested,
swfInfos: {recorded, tested, header}, frames, events?, snapshots, preview}`. `recorded` and
`tested` are `{player, date, durationMs, swfInfos}`; `tested` is `null` when there is no result.
Malformed nested `settings.settings` (old HelloWorld recordings) is unwrapped. A snapshot's
`diff` image is included only when that snapshot failed in the current run.

## CI workflows

Two workflows in `.github/workflows/` publish the status site to the `gh-pages` branch:

- `publish-pages.yml` runs on every push to `master` and on `workflow_dispatch`. It checks out
  the latest `master`, builds the player and the status UI, builds `dist-pages/` from the
  committed test results and publishes it to `gh-pages`.
- `auto-retest.yml` runs on `repository_dispatch` with type `away-module-updated` and on
  `workflow_dispatch`. When a package and version are supplied, it waits up to about 5 minutes
  for that version to appear on npm and fails if it does not. It then installs dependencies,
  upgrades `@awayjs/*` / `@awayfl/*` within the ranges in `package.json`, and fails if the
  installed version of the dispatched package is older than the dispatched version (for example
  when a `0.x` caret range excludes a minor bump). Only then does it run `npm version patch`,
  which updates the modules, builds `bin/`, runs all tests, commits the results and pushes the
  new version commit and tag to `master`. A second job then builds `dist-pages/` from the
  latest `master` (including the Jest results of the retest) and publishes it to `gh-pages`.
  Pushes made with `GITHUB_TOKEN` do not trigger `publish-pages.yml`, which is why
  `auto-retest.yml` publishes Pages itself.

Both publishing jobs use the job-level concurrency group `testsuite-gh-pages`, so they never
deploy at the same time, and both build the latest `master`.

Enable GitHub Pages for the repository from the `gh-pages` branch.

## Triggering a retest from a module release

Each `@awayfl/*` and `@awayjs/*` module repository has a `notify-testsuite.yml` workflow that
dispatches `away-module-updated` to this repository when the `version` in its `package.json`
changes on `dev`. The same dispatch can be sent by hand, after publishing to npm:

```bash
gh api repos/awayfl/awayfl-testsuite/dispatches \
  -f event_type=away-module-updated \
  -f 'client_payload[package]=@awayfl/swf-loader' \
  -f 'client_payload[version]=0.4.140'
```

Or from a workflow in the module repository:

```yaml
- name: Retest AwayFL TestSuite
  run: |
    curl -X POST -H "Authorization: Bearer ${{ secrets.TESTSUITE_DISPATCH_TOKEN }}" \
      -H "Accept: application/vnd.github+json" \
      https://api.github.com/repos/awayfl/awayfl-testsuite/dispatches \
      -d '{"event_type":"away-module-updated","client_payload":{"package":"@awayfl/swf-loader","version":"0.4.140"}}'
```

The token needs `repo` scope (or contents write) on `awayfl/awayfl-testsuite`.

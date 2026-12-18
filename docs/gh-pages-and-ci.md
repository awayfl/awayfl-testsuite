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
  data/tests/<category>/<swf>/<test>.json
  data/tests/<category>/<swf>/<test>/{recordetSnapshot_N,testSnapshot_N,screenshotDiff_N}.png
  player/                         copy of bin/
  .nojekyll
```

All paths are relative, so the bundle works under `/awayfl-testsuite/`.
Options:

- `--jest-results <file>`: tests that timed out or crashed in Jest become `error` instead of
  reusing a stale `testData.json`.
- `--clean`: delete `testData.json`, `testSnapshot_*.png` and `screenshotDiff_*.png` of all tests
  (run before the tests).

Preview links are `player/index.html?swf=<category>/<swf>` without a `port` parameter, so the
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

## CI workflow

``.github/workflows/run-tests.yml` (template at `docs/workflows/run-tests.yml`)` runs on push to `master`, on `workflow_dispatch`, and on
`repository_dispatch` with type `module-updated`. It installs dependencies, updates
`@awayjs/*` / `@awayfl/*` to the latest versions on `module-updated`, builds `bin/`, removes stale
output, runs the headless tests, builds `ui/` if present
(`cd ui && npm ci && npm run build:status`), builds `dist-pages/` and publishes it to `gh-pages`.
The job fails at the end if tests failed, after publishing the status.

Enable GitHub Pages for the repository from the `gh-pages` branch.

## Triggering a retest from a module release

In a module repository (for example `awayfl/swf-loader`), after publishing to npm:

```bash
gh api repos/awayfl/awayfl-testsuite/dispatches \
  -f event_type=module-updated \
  -f 'client_payload[module]=@awayfl/swf-loader' \
  -f 'client_payload[version]=0.4.140'
```

Or from a workflow in the module repository:

```yaml
- name: Retest AwayFL TestSuite
  run: |
    curl -X POST -H "Authorization: token ${{ secrets.TESTSUITE_DISPATCH_TOKEN }}" \
      -H "Accept: application/vnd.github+json" \
      https://api.github.com/repos/awayfl/awayfl-testsuite/dispatches \
      -d '{"event_type":"module-updated","client_payload":{"module":"@awayfl/swf-loader"}}'
```

The token needs `repo` scope (or contents write) on `awayfl/awayfl-testsuite`.

> **Enabling the workflow:** The workflow template is stored at `docs/workflows/run-tests.yml` (the bot's GitHub OAuth token does not carry the `workflow` scope). To enable it on GitHub Actions, move it to `.github/workflows/run-tests.yml` and push.

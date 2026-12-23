import {
  Counts,
  DEFAULT_TEST_SETTINGS,
  FrameDiff,
  FrameDiffMessage,
  Manifest,
  SnapshotDiffItem,
  Status,
  SwfEntry,
  SwfInfo,
  TestDetail,
  TestEntry,
  addStatusToCounts,
  emptyCounts,
  normalizeTags,
  unwrapSettings,
} from '../shared/types';

export interface ServerConfig {
  port: string;
  jestPath?: string;
  awayjsPath: string;
  awayjsWatchPath: string;
  testsDirectoryRoot: string;
  srcDirectoryRoot?: string;
  awayflEntryHtml?: string;
}

export interface RawServerAll {
  name: string;
  tree: RawTreeNode;
  config: ServerConfig;
  defaultSettings: Record<string, unknown>;
}

interface RawTreeNode {
  dirs?: Record<string, RawTreeNode>;
  swfs?: Record<string, RawSwfNode>;
}

interface RawSwfNode {
  name?: string;
  swfPath: string;
  awayflPlayer: string;
  settings?: Record<string, unknown>;
  tests?: Record<string, RawTestNode>;
}

interface RawFrame {
  frameIdx: number;
  messages: string[];
}

interface RawRunData {
  player?: string;
  duration?: number;
  date?: string;
  url?: string;
  swf?: string;
  swfInfos?: SwfInfo | null;
  settings?: Record<string, unknown>;
  frames?: RawFrame[];
  events?: Record<string, unknown[]>;
  result?: string;
  message?: string;
}

interface RawTestNode {
  name: string;
  swfPath: string;
  test: string;
  awayflPlayer: string;
  recordetData: RawRunData;
  testData?: RawRunData;
}

export interface NormalizedServerData {
  projectName: string;
  config: ServerConfig;
  defaultSettings: Record<string, unknown>;
  manifest: Manifest;
  details: Map<string, TestDetail>;
  deletePaths: Map<string, string>; // testId -> tree__dirs__... string for /deleteTest
  swfPlayers: Map<string, string>; // swfId -> awayflPlayer ("index")
}

export function getDefaultApiBase(): string {
  const qp = new URLSearchParams(window.location.search);
  const fromQuery = qp.get('api');
  if (fromQuery) return fromQuery.replace(/\/+$/, '');

  const saved = localStorage.getItem('awayfl-author-api');
  if (saved) return saved.replace(/\/+$/, '');

  // served by the viewer itself (port 80 shows no port in the URL)
  if (!window.location.port || window.location.port === '80') {
    return window.location.origin;
  }
  return 'http://localhost';
}

function buildFrameDiffs(
  recFrames: RawFrame[],
  testFrames: RawFrame[] | undefined,
  assetBaseUrl: string
): { frames: FrameDiff[]; snapshots: SnapshotDiffItem[] } {
  const maxLen = Math.max(recFrames.length, testFrames?.length ?? 0);
  const frames: FrameDiff[] = [];
  const snapshotMap = new Map<number, SnapshotDiffItem>();

  for (let i = 0; i < maxLen; i++) {
    const rf = recFrames[i];
    const tf = testFrames?.[i];
    const recMsgs = rf?.messages ?? [];
    const testMsgs = tf?.messages ?? [];
    const mLen = Math.max(recMsgs.length, testMsgs.length);
    const messages: FrameDiffMessage[] = [];
    let frameMatch = Boolean(rf && tf && rf.frameIdx === tf.frameIdx && recMsgs.length === testMsgs.length);

    for (let m = 0; m < mLen; m++) {
      const rm = m < recMsgs.length ? recMsgs[m] : null;
      const tm = m < testMsgs.length ? testMsgs[m] : null;
      let snapIdx: number | undefined;

      if (rm && rm.startsWith('AWAYFLTEST SNAPSHOT ')) {
        const idx = Number(rm.replace('AWAYFLTEST SNAPSHOT ', '').replace('#FAILED', ''));
        if (!Number.isNaN(idx)) {
          snapIdx = idx;
          const failed = Boolean(tm && tm.includes('#FAILED'));
          const hasActual = Boolean(tm && tm.startsWith('AWAYFLTEST SNAPSHOT '));
          snapshotMap.set(idx, {
            index: idx,
            frameIdx: rf?.frameIdx ?? null,
            baseline: `${assetBaseUrl}/recordetSnapshot_${idx}.png`,
            actual: hasActual ? `${assetBaseUrl}/testSnapshot_${idx}.png` : null,
            diff: failed ? `${assetBaseUrl}/screenshotDiff_${idx}.png` : null,
            status: !hasActual ? 'missing' : failed ? 'failed' : 'passed',
          });
        }
      }

      const msgMatch = rm !== null && tm !== null && rm === tm && !tm.includes('#FAILED');
      if (!msgMatch) frameMatch = false;
      messages.push({
        recorded: rm,
        tested: tm,
        match: msgMatch,
        ...(snapIdx !== undefined ? { snapshot: snapIdx } : {}),
      });
    }

    frames.push({
      recordedFrameIdx: rf ? rf.frameIdx : null,
      testedFrameIdx: tf ? tf.frameIdx : null,
      match: frameMatch,
      messages,
    });
  }

  return {
    frames,
    snapshots: Array.from(snapshotMap.values()).sort((a, b) => a.index - b.index),
  };
}

export function normalizeServerAll(raw: RawServerAll, apiBase: string): NormalizedServerData {
  const swfs: SwfEntry[] = [];
  const tests: TestEntry[] = [];
  const details = new Map<string, TestDetail>();
  const deletePaths = new Map<string, string>();
  const swfPlayers = new Map<string, string>();

  const summary = emptyCounts();
  const byCategory: Record<string, Counts> = {};
  const byTag: Record<string, Counts> = {};
  const byAsVersion: Record<'2' | '3', Counts> = {
    '2': emptyCounts(),
    '3': emptyCounts(),
  };

  const testsRoot = (raw.config.testsDirectoryRoot || 'tests/').replace(/^\/+|\/+$/g, '');
  const awayjsPath = raw.config.awayjsPath || `${raw.config.port || '80'}/bin/`;

  const walk = (node: RawTreeNode, dirSegments: string[], treePath: string[]) => {
    if (node.dirs) {
      for (const [dirName, child] of Object.entries(node.dirs)) {
        walk(child, [...dirSegments, dirName], [...treePath, 'dirs', dirName]);
      }
    }

    if (node.swfs) {
      for (const [swfName, swfNode] of Object.entries(node.swfs)) {
        const swfId = (swfNode.swfPath || [...dirSegments, swfName].join('/')).replace(/\\/g, '/').replace(/^\/+/, '');
        const category = dirSegments.join('/') || 'uncategorized';
        const mergedSettings: Record<string, unknown> = {
          ...DEFAULT_TEST_SETTINGS,
          ...(raw.defaultSettings || {}),
          ...unwrapSettings(swfNode.settings),
        };
        const explicitTags = normalizeTags(mergedSettings.tags);
        const effectiveTags = explicitTags.length > 0 ? explicitTags : [category];

        const swfCounts = emptyCounts();
        const swfTestIds: string[] = [];
        let detectedInfo: SwfInfo | null = null;

        const swfTreePath = [...treePath, 'swfs', swfName];
        const previewUrl = `http://localhost:${awayjsPath}${swfNode.awayflPlayer || 'index'}.html?swf=${encodeURIComponent(swfId)}`;
        swfPlayers.set(swfId, swfNode.awayflPlayer || 'index');

        const rawTests = swfNode.tests || {};
        for (const [testName, tNode] of Object.entries(rawTests)) {
          const testId = `${swfId}/${testName}`;
          swfTestIds.push(testId);
          deletePaths.set(testId, [...swfTreePath, 'tests', testName].join('__'));

          const rec = tNode.recordetData || {};
          const td = tNode.testData;
          const recInfo = rec.swfInfos ?? null;
          const testInfo = td?.swfInfos ?? null;
          if (!detectedInfo && (recInfo || testInfo)) {
            detectedInfo = recInfo || testInfo;
          }

          let status: Status = 'untested';
          if (td) {
            status = td.result === 'success' ? 'passed' : 'failed';
          }

          const assetBaseUrl = `${apiBase}/${testsRoot}/${swfId}/${testName}`;
          const recFrames = rec.frames || [];
          const testFrames = td?.frames;
          const { frames, snapshots } = buildFrameDiffs(recFrames, testFrames, assetBaseUrl);

          const asVal = recInfo?.asVersion ?? testInfo?.asVersion ?? null;
          const asVersion: 2 | 3 | null = asVal === 2 || asVal === 3 ? asVal : null;
          const recSettings = unwrapSettings(rec.settings);
          const recordedWith: 'awayfl' | 'flashplayer' =
            rec.player === 'flashplayer' ? 'flashplayer' : 'awayfl';

          const entry: TestEntry = {
            id: testId,
            swfId,
            name: testName,
            category,
            recordedWith,
            tags: effectiveTags,
            status,
            ...(td?.message ? { message: td.message } : {}),
            asVersion,
            onlyTraces: Boolean(recSettings.onlyTraces ?? mergedSettings.onlyTraces),
            frames: {
              recorded: recFrames.length,
              tested: testFrames ? testFrames.length : null,
            },
            snapshots: {
              total: snapshots.length,
              failed: snapshots.filter((s) => s.status === 'failed').length,
            },
            ...(rec.date ? { recordedAt: rec.date } : {}),
            ...(td?.date ? { testedAt: td.date } : {}),
            ...(td?.duration != null ? { durationMs: td.duration } : {}),
            detail: `${assetBaseUrl}/testData.json`,
            preview: previewUrl,
          };

          tests.push(entry);
          addStatusToCounts(swfCounts, status);
          addStatusToCounts(summary, status);

          if (!byCategory[category]) byCategory[category] = emptyCounts();
          addStatusToCounts(byCategory[category], status);

          for (const tg of effectiveTags) {
            if (!byTag[tg]) byTag[tg] = emptyCounts();
            addStatusToCounts(byTag[tg], status);
          }

          if (asVersion === 2 || asVersion === 3) {
            addStatusToCounts(byAsVersion[String(asVersion) as '2' | '3'], status);
          }

          const detail: TestDetail = {
            schemaVersion: 1,
            id: testId,
            swfId,
            status,
            ...(td?.message ? { message: td.message } : {}),
            settings: { ...mergedSettings, ...recSettings },
            recorded: {
              player: rec.player || 'unknown',
              date: rec.date || '—',
              durationMs: rec.duration ?? 0,
              swfInfos: recInfo,
            },
            tested: td
              ? {
                  player: td.player || 'awayflplayer',
                  date: td.date || '—',
                  durationMs: td.duration ?? 0,
                  swfInfos: testInfo,
                }
              : null,
            swfInfos: {
              recorded: recInfo,
              tested: testInfo,
              header: null,
            },
            frames,
            ...(rec.events ? { events: rec.events } : {}),
            snapshots,
            preview: previewUrl,
          };
          details.set(testId, detail);
        }

        if (!byCategory[category]) byCategory[category] = emptyCounts();

        swfs.push({
          id: swfId,
          name: swfName,
          category,
          swf: `${apiBase}/src/tests/${swfId}.swf`,
          meta: {
            asVersion:
              detectedInfo?.asVersion === 2 || detectedInfo?.asVersion === 3
                ? (detectedInfo.asVersion as 2 | 3)
                : null,
            swfVersion: detectedInfo?.swfVersion ?? null,
            frameRate: detectedInfo?.frameRate ?? null,
            width: detectedInfo?.width ?? null,
            height: detectedInfo?.height ?? null,
            source: 'recorded',
          },
          settings: mergedSettings,
          tests: swfTestIds,
          tags: effectiveTags,
          preview: previewUrl,
          counts: swfCounts,
        });
      }
    }
  };

  walk(raw.tree || {}, [], ['tree']);

  const categories = Object.entries(byCategory)
    .map(([catPath, counts]) => ({
      path: catPath,
      name: catPath.split('/').pop() || catPath,
      counts,
    }))
    .sort((a, b) => a.path.localeCompare(b.path));

  const tags = Object.entries(byTag)
    .map(([name, counts]) => ({ name, counts }))
    .sort((a, b) => b.counts.total - a.counts.total || a.name.localeCompare(b.name));

  const manifest: Manifest = {
    schemaVersion: 1,
    generatedAt: new Date().toISOString(),
    run: {
      id: 'local',
      branch: 'local',
      commit: 'working-tree',
      packages: {},
    },
    summary: {
      ...summary,
      swfs: swfs.length,
      byCategory,
      byTag,
      byAsVersion,
    },
    categories,
    tags,
    swfs,
    tests,
    player: {
      url: `http://localhost:${awayjsPath}index.html`,
    },
  };

  return {
    projectName: raw.name || 'awayfl-testsuite',
    config: raw.config,
    defaultSettings: raw.defaultSettings || DEFAULT_TEST_SETTINGS,
    manifest,
    details,
    deletePaths,
    swfPlayers,
  };
}

export async function fetchServerAll(apiBase: string): Promise<NormalizedServerData> {
  const res = await fetch(`${apiBase}/all`, { cache: 'no-cache' });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} from ${apiBase}/all`);
  }
  const raw = (await res.json()) as RawServerAll;
  return normalizeServerAll(raw, apiBase);
}

export async function deleteTestOnServer(apiBase: string, deletePath: string): Promise<void> {
  const res = await fetch(`${apiBase}/deleteTest?test=${encodeURIComponent(deletePath)}`);
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} deleting test`);
  }
}

export async function triggerFlashRecorder(
  apiBase: string,
  swfId: string,
  port: string,
  awayflPlayer: string
): Promise<void> {
  const url = `${apiBase}/FlashRecorder/?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}&testURL=${encodeURIComponent(awayflPlayer)}`;
  const res = await fetch(url);
  if (!res.ok) {
    const detail = (await res.text().catch(() => '')).trim();
    throw new Error(detail ? `HTTP ${res.status}: ${detail}` : `HTTP ${res.status} launching FlashRecorder`);
  }
}

export interface ApiResult<T> {
  ok: boolean;
  unsupported?: boolean;
  error?: string;
  data?: T;
}

export async function saveSettingsOnServer(
  apiBase: string,
  swfId: string,
  settings: Record<string, unknown>
): Promise<ApiResult<{ swf: string; settings: Record<string, unknown> }>> {
  const res = await fetch(`${apiBase}/saveSettings`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ swf: swfId, settings }),
  });

  if (res.status === 404 || res.status === 405) {
    return {
      ok: false,
      unsupported: true,
      error:
        'This viewer.js instance does not implement POST /saveSettings yet. Update viewer.js to enable saving settings.',
    };
  }

  let body: Record<string, unknown> = {};
  try {
    body = (await res.json()) as Record<string, unknown>;
  } catch {
    // non-json response
  }

  if (!res.ok || body.ok === false) {
    return {
      ok: false,
      error: (typeof body.error === 'string' && body.error) || `HTTP ${res.status} saving settings`,
    };
  }

  return {
    ok: true,
    data: {
      swf: String(body.swf ?? swfId),
      settings: (body.settings as Record<string, unknown>) ?? settings,
    },
  };
}

export async function addSwfOnServer(
  apiBase: string,
  payload: { category: string; name: string; dataBase64: string; tags?: string[] }
): Promise<ApiResult<{ swf: string; path: string }>> {
  const res = await fetch(`${apiBase}/addSwf`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });

  if (res.status === 404 || res.status === 405) {
    return {
      ok: false,
      unsupported: true,
      error:
        'This viewer.js instance does not implement POST /addSwf yet. Update viewer.js to enable uploading SWFs.',
    };
  }

  let body: Record<string, unknown> = {};
  try {
    body = (await res.json()) as Record<string, unknown>;
  } catch {
    // non-json
  }

  if (!res.ok || body.ok === false) {
    return {
      ok: false,
      error: (typeof body.error === 'string' && body.error) || `HTTP ${res.status} uploading SWF`,
    };
  }

  return {
    ok: true,
    data: {
      swf: String(body.swf ?? `${payload.category}/${payload.name}`),
      path: String(body.path ?? `src/tests/${payload.category}/${payload.name}.swf`),
    },
  };
}

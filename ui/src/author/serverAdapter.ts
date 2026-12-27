import {
  Counts,
  DEFAULT_TEST_SETTINGS,
  FrameDiff,
  FrameDiffMessage,
  HistoryEntry,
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
  activeBaseline?: string | null;
  header?: SwfInfo | null;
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

  // Vite dev servers are not the viewer
  if (window.location.port === '5173' || window.location.port === '5174') {
    return 'http://localhost:8080';
  }
  // served by the viewer itself (any port)
  return window.location.origin;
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
  const byTag: Record<string, Counts> = {};
  const byAsVersion: Record<'2' | '3', Counts> = {
    '2': emptyCounts(),
    '3': emptyCounts(),
  };

  const testsRoot = (raw.config.testsDirectoryRoot || 'tests/').replace(/^\/+|\/+$/g, '');
  const awayjsPath = raw.config.awayjsPath || `${raw.config.port || '8080'}/bin/`;

  const walk = (node: RawTreeNode, dirSegments: string[], treePath: string[]) => {
    if (node.dirs) {
      for (const [dirName, child] of Object.entries(node.dirs)) {
        walk(child, [...dirSegments, dirName], [...treePath, 'dirs', dirName]);
      }
    }

    if (node.swfs) {
      for (const [swfName, swfNode] of Object.entries(node.swfs)) {
        const swfId = (swfNode.swfPath || [...dirSegments, swfName].join('/')).replace(/\\/g, '/').replace(/^\/+/, '');
        const headerInfo = swfNode.header ?? null;
        const mergedSettings: Record<string, unknown> = {
          ...DEFAULT_TEST_SETTINGS,
          ...(raw.defaultSettings || {}),
          ...unwrapSettings(swfNode.settings),
        };
        // tags come only from settings.json; never fall back to a folder/category name
        const effectiveTags = normalizeTags(mergedSettings.tags);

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
            category: '',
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
              header: headerInfo,
            },
            frames,
            ...(rec.events ? { events: rec.events } : {}),
            snapshots,
            preview: previewUrl,
          };
          details.set(testId, detail);
        }

        swfs.push({
          id: swfId,
          name: swfName,
          category: '',
          swf: `${apiBase}/src/tests/${swfId}.swf`,
          meta: headerInfo
            ? {
                asVersion:
                  headerInfo.asVersion === 2 || headerInfo.asVersion === 3 ? (headerInfo.asVersion as 2 | 3) : null,
                swfVersion: headerInfo.swfVersion ?? null,
                frameRate: headerInfo.frameRate ?? null,
                width: headerInfo.width ?? null,
                height: headerInfo.height ?? null,
                source: 'swfHeader',
              }
            : {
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
          activeBaseline: swfNode.activeBaseline ?? null,
          preview: previewUrl,
          counts: swfCounts,
        });
      }
    }
  };

  walk(raw.tree || {}, [], ['tree']);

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
      byCategory: {},
      byTag,
      byAsVersion,
    },
    categories: [],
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

export async function fetchTestHistory(apiBase: string, swfId: string): Promise<HistoryEntry[]> {
  const res = await fetch(`${apiBase}/testHistory?swf=${encodeURIComponent(swfId)}`, { cache: 'no-cache' });
  if (!res.ok) {
    throw new Error(`HTTP ${res.status} from ${apiBase}/testHistory`);
  }
  const data = (await res.json()) as HistoryEntry[];
  return Array.isArray(data) ? data : [];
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
        'This server.js instance does not implement POST /saveSettings yet. Update server.js to enable saving settings.',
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
  payload: { name: string; dataBase64: string; tags?: string[] }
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
        'This server.js instance does not implement POST /addSwf yet. Update server.js to enable uploading SWFs.',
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
      swf: String(body.swf ?? payload.name),
      path: String(body.path ?? `src/tests/${payload.name}.swf`),
    },
  };
}

async function postJson(
  url: string,
  body: unknown
): Promise<{ status: number; body: Record<string, unknown> }> {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  let parsed: Record<string, unknown> = {};
  try {
    parsed = (await res.json()) as Record<string, unknown>;
  } catch {
    // non-json response
  }
  return { status: res.status, body: parsed };
}

function errorText(body: Record<string, unknown>, fallback: string): string {
  return (typeof body.error === 'string' && body.error) || fallback;
}

export interface CreateTestResult {
  swf: string;
  sourcePath?: string;
  built?: boolean;
  compilerOutput?: string;
}

/** POST /createTest { name, tags, asVersion: 3, build: true, force: false } */
export async function createTestOnServer(
  apiBase: string,
  payload: { name: string; tags: string[]; force?: boolean }
): Promise<ApiResult<CreateTestResult> & { compilerOutput?: string; swf?: string }> {
  const { status, body } = await postJson(`${apiBase}/createTest`, {
    name: payload.name,
    tags: payload.tags,
    asVersion: 3,
    build: true,
    force: payload.force ?? false,
  });
  if (status === 404 || status === 405) {
    return {
      ok: false,
      unsupported: true,
      error: 'This server.js instance does not implement POST /createTest yet. Update server.js to enable creating tests.',
    };
  }
  const compilerOutput = typeof body.compilerOutput === 'string' ? body.compilerOutput : undefined;
  if (status < 200 || status >= 300 || body.ok === false) {
    return {
      ok: false,
      error: errorText(body, `HTTP ${status} creating test`),
      compilerOutput,
      swf: typeof body.swf === 'string' ? body.swf : undefined,
    };
  }
  return {
    ok: true,
    data: {
      swf: String(body.swf ?? payload.name),
      sourcePath: typeof body.sourcePath === 'string' ? body.sourcePath : undefined,
      built: typeof body.built === 'boolean' ? body.built : undefined,
      compilerOutput,
    },
  };
}

export interface SourceFileInfo {
  name: string;
  path: string;
}

export interface SourceResult {
  swf: string;
  files: SourceFileInfo[];
  mainFile: string;
  file: string;
  content: string;
  hasBuildScript: boolean;
}

/** GET /source?swf=<name>[&file=<filename>] */
export async function fetchSourceOnServer(
  apiBase: string,
  swf: string,
  file?: string
): Promise<ApiResult<SourceResult> & { notFound?: boolean }> {
  const qs = new URLSearchParams({ swf });
  if (file) qs.set('file', file);
  const res = await fetch(`${apiBase}/source?${qs.toString()}`, { cache: 'no-cache' });
  let body: Record<string, unknown> = {};
  try {
    body = (await res.json()) as Record<string, unknown>;
  } catch {
    // non-json
  }
  if (res.status === 404 || res.status === 405) {
    return {
      ok: false,
      notFound: true,
      error: errorText(body, `No editable AS3 source found for ${swf}`),
    };
  }
  if (!res.ok || body.ok === false) {
    return { ok: false, error: errorText(body, `HTTP ${res.status} loading source`) };
  }
  const files = Array.isArray(body.files)
    ? (body.files as Record<string, unknown>[]).map((f) => ({
        name: String(f.name ?? ''),
        path: String(f.path ?? ''),
      }))
    : [];
  return {
    ok: true,
    data: {
      swf: String(body.swf ?? swf),
      files,
      mainFile: String(body.mainFile ?? file ?? `${swf}.as`),
      file: String(body.file ?? file ?? body.mainFile ?? `${swf}.as`),
      content: typeof body.content === 'string' ? body.content : '',
      hasBuildScript: Boolean(body.hasBuildScript),
    },
  };
}

/** POST /saveSource { swf, file, content } */
export async function saveSourceOnServer(
  apiBase: string,
  payload: { swf: string; file: string; content: string }
): Promise<ApiResult<{ swf: string; file: string; path: string }>> {
  const { status, body } = await postJson(`${apiBase}/saveSource`, payload);
  if (status < 200 || status >= 300 || body.ok === false) {
    return { ok: false, error: errorText(body, `HTTP ${status} saving source`) };
  }
  return {
    ok: true,
    data: {
      swf: String(body.swf ?? payload.swf),
      file: String(body.file ?? payload.file),
      path: String(body.path ?? `test_sources/${payload.swf}/${payload.file}`),
    },
  };
}

/** POST /buildTest { swf } */
export async function buildTestOnServer(
  apiBase: string,
  swf: string
): Promise<ApiResult<{ swf: string; swfPath: string; output: string }> & { output?: string }> {
  const { status, body } = await postJson(`${apiBase}/buildTest`, { swf });
  const output = typeof body.output === 'string' ? body.output : undefined;
  if (status < 200 || status >= 300 || body.ok === false) {
    return { ok: false, error: errorText(body, `HTTP ${status} building test`), output };
  }
  return {
    ok: true,
    data: {
      swf: String(body.swf ?? swf),
      swfPath: String(body.swfPath ?? `src/tests/${swf}.swf`),
      output: output ?? '',
    },
  };
}

/** POST /copySwfToBin { swf } - copies src/tests/<swf>.swf to bin/tests/<swf>.swf */
export async function copySwfToBinOnServer(
  apiBase: string,
  swf: string
): Promise<ApiResult<{ swf: string; path: string }>> {
  const { status, body } = await postJson(`${apiBase}/copySwfToBin`, { swf });
  if (status < 200 || status >= 300 || body.ok === false) {
    return { ok: false, error: errorText(body, `HTTP ${status} copying SWF`) };
  }
  return {
    ok: true,
    data: { swf: String(body.swf ?? swf), path: String(body.path ?? `bin/tests/${swf}.swf`) },
  };
}

export interface LocalConfig {
  exists: boolean;
  pathToFPDebugger: string;
  pathToFPLogs: string;
  pathToFPDebuggerEffective: string;
  pathToFPLogsEffective: string;
}

function asLocalConfig(body: Record<string, unknown>): LocalConfig {
  const str = (v: unknown) => (typeof v === 'string' ? v : '');
  return {
    exists: body.exists === true,
    pathToFPDebugger: str(body.pathToFPDebugger),
    pathToFPLogs: str(body.pathToFPLogs),
    pathToFPDebuggerEffective: str(body.pathToFPDebuggerEffective),
    pathToFPLogsEffective: str(body.pathToFPLogsEffective),
  };
}

export async function fetchLocalConfig(apiBase: string): Promise<LocalConfig> {
  const res = await fetch(`${apiBase}/localConfig`, { cache: 'no-cache' });
  const body = (await res.json()) as Record<string, unknown>;
  if (!res.ok) throw new Error(errorText(body, `HTTP ${res.status}`));
  return asLocalConfig(body);
}

export async function saveLocalConfig(
  apiBase: string,
  payload: { pathToFPDebugger: string; pathToFPLogs: string }
): Promise<LocalConfig> {
  const { status, body } = await postJson(`${apiBase}/saveLocalConfig`, payload);
  if (status >= 400 || body.ok === false) throw new Error(errorText(body, `HTTP ${status}`));
  return asLocalConfig(body);
}

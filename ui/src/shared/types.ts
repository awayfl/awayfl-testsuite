export type Status = 'passed' | 'failed' | 'error' | 'untested';

export interface Counts {
  total: number;
  passed: number;
  failed: number;
  error: number;
  untested: number;
}

export interface SwfInfo {
  frameRate: number;
  swfVersion: number;
  asVersion: number;
  width: number;
  height: number;
}

export interface SwfMeta {
  asVersion: 2 | 3 | null;
  swfVersion: number | null;
  frameRate: number | null;
  width: number | null;
  height: number | null;
  source: 'swfHeader' | 'recorded';
}

export interface RunInfo {
  id: string;
  url?: string;
  branch: string;
  commit: string;
  trigger?: 'push' | 'pull_request' | 'schedule' | 'manual';
  durationMs?: number;
  packages: Record<string, string>;
  packageCommits?: Record<string, string>;
}

export interface CategoryEntry {
  path: string;
  name: string;
  counts: Counts;
}

export interface TagEntry {
  name: string;
  counts: Counts;
}

export interface SwfEntry {
  id: string;
  name: string;
  category: string;
  swf: string;
  swfBytes?: number;
  meta: SwfMeta;
  settings: Record<string, unknown>;
  tests: string[];
  tags?: string[];
  /** Recording folder used as the single active baseline (viewer /all and gh-pages manifest). */
  activeBaseline?: string | null;
  preview: string;
  counts: Counts;
}

export interface TestEntry {
  id: string;
  swfId: string;
  name: string;
  category: string;
  recordedWith: 'awayfl' | 'flashplayer';
  tags?: string[];
  status: Status;
  message?: string;
  asVersion: 2 | 3 | null;
  onlyTraces: boolean;
  frames: {
    recorded: number;
    tested: number | null;
  };
  snapshots: {
    total: number;
    failed: number;
  };
  recordedAt?: string;
  testedAt?: string;
  durationMs?: number;
  detail: string;
  preview: string;
}

export interface Manifest {
  schemaVersion: 1;
  generatedAt: string;
  run: RunInfo;
  summary: Counts & {
    swfs: number;
    byCategory: Record<string, Counts>;
    byTag?: Record<string, Counts>;
    byAsVersion: Record<'2' | '3', Counts>;
  };
  categories: CategoryEntry[];
  tags?: TagEntry[];
  swfs: SwfEntry[];
  tests: TestEntry[];
  player: {
    url: string;
  };
}

export interface RunSide {
  player: string;
  date: string;
  durationMs: number;
  swfInfos: SwfInfo | null;
}

export interface FrameDiffMessage {
  recorded: string | null;
  tested: string | null;
  match: boolean;
  snapshot?: number;
}

export interface FrameDiff {
  recordedFrameIdx: number | null;
  testedFrameIdx: number | null;
  match: boolean;
  messages: FrameDiffMessage[];
}

export interface SnapshotDiffItem {
  index: number;
  frameIdx: number | null;
  baseline: string | null;
  actual: string | null;
  diff: string | null;
  status: 'passed' | 'failed' | 'missing';
}

export interface TestDetail {
  schemaVersion: 1;
  id: string;
  swfId: string;
  status: Status;
  message?: string;
  settings: Record<string, unknown>;
  recorded: RunSide;
  tested: RunSide | null;
  swfInfos: {
    recorded: SwfInfo | null;
    tested: SwfInfo | null;
    header: SwfInfo | null;
  };
  frames: FrameDiff[];
  events?: Record<string, unknown[]>;
  snapshots: SnapshotDiffItem[];
  preview: string;
  /** Committed run history from git (static status pages). */
  history?: HistoryEntry[];
}

export interface FilterState {
  q: string;
  status: Status | 'all';
  asVersion: 'all' | '2' | '3';
  recordedWith: 'all' | 'awayfl' | 'flashplayer';
  tags: string[];
  tagMode: 'any' | 'all';
}

export type Selection =
  | { kind: 'test'; id: string }
  | { kind: 'swf'; id: string }
  | null;

export interface HistoryEntry {
  commit: string;
  date: string;
  /** Testsuite release tag the result shipped in, e.g. v0.0.8 */
  version: string | null;
  awayflVersion: string | null;
  commitMessage: string;
  baseline: string;
  result: 'success' | 'failed' | 'unknown';
  error?: string;
}

export type InspectorTab = 'overview' | 'traces' | 'snapshots' | 'properties' | 'history' | 'source';

export function emptyCounts(): Counts {
  return { total: 0, passed: 0, failed: 0, error: 0, untested: 0 };
}

export function addStatusToCounts(counts: Counts, status: Status): void {
  counts.total += 1;
  counts[status] += 1;
}

export function formatDuration(ms?: number | null): string {
  if (ms == null || Number.isNaN(ms)) return '—';
  if (ms < 1000) return `${Math.round(ms)}ms`;
  if (ms < 60000) return `${(ms / 1000).toFixed(2)}s`;
  const mins = Math.floor(ms / 60000);
  const secs = ((ms % 60000) / 1000).toFixed(1);
  return `${mins}m ${secs}s`;
}

export function formatBytes(bytes?: number | null): string {
  if (bytes == null) return '—';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

export function unwrapSettings(raw: unknown): Record<string, unknown> {
  if (!raw || typeof raw !== 'object') return {};
  const obj = raw as Record<string, unknown>;
  if (obj.settings && typeof obj.settings === 'object' && !Array.isArray(obj.settings)) {
    return { ...(obj.settings as Record<string, unknown>) };
  }
  return { ...obj };
}

export const RECOMMENDED_TAGS = [
  'shapes',
  'lines',
  'bitmaps',
  'filters',
  'blendmodes',
  'timeline_playhead',
  'mouse_touch_handling',
  'order_of_execution',
  'text',
  'ui_components',
  'events',
  'geom',
] as const;

export function normalizeTagSlug(raw: string): string {
  return raw
    .trim()
    .toLowerCase()
    .replace(/[\s\-]+/g, '_')
    .replace(/[^a-z0-9_]/g, '')
    .replace(/_+/g, '_')
    .replace(/^_+|_+$/g, '');
}

export function normalizeTags(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of raw) {
    if (typeof item !== 'string') continue;
    const slug = normalizeTagSlug(item);
    if (slug && !seen.has(slug)) {
      seen.add(slug);
      out.push(slug);
    }
  }
  return out;
}

export const DEFAULT_TEST_SETTINGS = {
  onlyTraces: true,
  snapShotFrames: 0,
  stopRecAfterFrame: 10,
  recordInput: false,
  recordMouseMove: false,
  snapShotOnMouseDown: false,
  snapShotOnMouseUP: false,
  tags: [] as string[],
};

export type TestSettingsShape = typeof DEFAULT_TEST_SETTINGS;

const BASE_APP_TITLE = 'Testsuite';

/**
 * Formats the app header title, rendering plain "Testsuite" for the default
 * awayfl-testsuite repo (or empty/matching names) and "Testsuite · <project>"
 * when pointed at another project.
 */
export function formatAppTitle(projectName?: string | null): string {
  const trimmed = projectName?.trim();
  if (!trimmed) return BASE_APP_TITLE;
  const normProj = trimmed.toLowerCase().replace(/[^a-z0-9]/g, '');
  if (!normProj || normProj === 'testsuite' || normProj === 'awayfltestsuite') {
    return BASE_APP_TITLE;
  }
  return `${BASE_APP_TITLE} · ${trimmed}`;
}

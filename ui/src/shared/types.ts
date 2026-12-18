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
}

export interface FilterState {
  q: string;
  status: Status | 'all';
  category: string; // '' means all
  asVersion: 'all' | '2' | '3';
  recordedWith: 'all' | 'awayfl' | 'flashplayer';
  tags: string[];
  tagMode: 'any' | 'all';
  view: 'tree' | 'flat';
}

export type Selection =
  | { kind: 'test'; id: string }
  | { kind: 'swf'; id: string }
  | null;

export type InspectorTab = 'overview' | 'traces' | 'snapshots' | 'settings';

export function emptyCounts(): Counts {
  return { total: 0, passed: 0, failed: 0, error: 0, untested: 0 };
}

export function addStatusToCounts(counts: Counts, status: Status): void {
  counts.total += 1;
  counts[status] += 1;
}

const UPPER_TOKENS = new Set([
  'ui',
  'as',
  'as2',
  'as3',
  'fp',
  'fp9',
  'swf',
  'avm',
  'avm1',
  'avm2',
  'html',
  'xml',
  'api',
  '2d',
  '3d',
  'io',
  'url',
  'css',
  'rgb',
  'gpu',
]);

const LOWER_TOKENS = new Set(['of', 'and', 'in', 'on', 'to', 'for', 'the', 'by', 'with']);

export function formatCategorySegment(segment: string): string {
  if (!segment) return '';
  const words = segment.split(/[_\-\s]+/).filter(Boolean);
  return words
    .map((word, idx) => {
      const lower = word.toLowerCase();
      if (UPPER_TOKENS.has(lower)) return lower.toUpperCase();
      if (idx > 0 && LOWER_TOKENS.has(lower)) return lower;
      return lower.charAt(0).toUpperCase() + lower.slice(1);
    })
    .join(' ');
}

export function formatCategoryLabel(categoryPath: string): string {
  if (!categoryPath) return 'Root';
  return categoryPath
    .split('/')
    .filter(Boolean)
    .map(formatCategorySegment)
    .join(' / ');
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

export const RECOMMENDED_CATEGORIES = [
  { path: 'shapes', label: 'Shapes', hint: 'Vector fills, paths, curves, primitives' },
  { path: 'lines', label: 'Lines', hint: 'Strokes, caps, joints, hairlines, scaling' },
  { path: 'bitmaps', label: 'Bitmaps', hint: 'BitmapData, smoothing, draw, copyPixels' },
  { path: 'filters', label: 'Filters', hint: 'Blur, Glow, DropShadow, ColorMatrix' },
  { path: 'blendmodes', label: 'Blend Modes', hint: 'Multiply, Add, Screen, Alpha, Erase' },
  { path: 'timeline_playhead', label: 'Timeline Playhead', hint: 'Frames, gotoAndPlay/Stop, labels, scenes' },
  { path: 'mouse_touch_handling', label: 'Mouse / Touch Handling', hint: 'Hit testing, mouse/touch events, drag & drop' },
  { path: 'order_of_execution', label: 'Order of Execution', hint: 'Constructors, frame scripts, enterFrame order' },
  { path: 'text', label: 'Text', hint: 'TextField, fonts, HTML text, layout' },
  { path: 'ui_components', label: 'UI Components', hint: 'Buttons, sliders, scroll panes, inputs' },
  { path: 'events', label: 'Events', hint: 'Event dispatch, bubbling, capture, listeners' },
  { path: 'geom', label: 'Geom', hint: 'Point, Matrix, Rectangle, Vector3D' },
] as const;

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

import { parseSearch, tagTermMode } from './search';
import {
  Counts,
  FilterState,
  Status,
  SwfEntry,
  TestEntry,
  addStatusToCounts,
  emptyCounts,
} from './types';

/** One row per test (SWF). Its recordings are combined into a single result: the active baseline. */
export interface TestRow {
  swf: SwfEntry;
  /** Recording whose result is shown: the test's single active baseline. */
  result: TestEntry | null;
  status: Status;
  recordings: TestEntry[];
}

function recordingIndex(name: string): number {
  const m = name.match(/_(\d+)$/);
  return m ? Number(m[1]) : -1;
}

/**
 * Parses a recording date: ISO, "23/12/2026, 01:28:37" (day/month),
 * "12/18/2026, 9:03:24 PM" (month/day), "13.7.2020, 03:47:40" (day.month).
 */
function parseRecordedDate(value: string | undefined): number | null {
  if (!value) return null;
  const str = value.trim();
  const dotted = /^(\d{1,2})\.(\d{1,2})\.(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?$/.exec(str);
  const m =
    dotted ||
    /^(\d{1,2})\/(\d{1,2})\/(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)?$/i.exec(str);
  if (m) {
    const a = Number(m[1]);
    const b = Number(m[2]);
    let day: number;
    let month: number;
    if (dotted || (!m[7] && a > 12)) [day, month] = [a, b];
    else if (m[7] || b > 12) [month, day] = [a, b];
    else [day, month] = [a, b];
    let h = Number(m[4]);
    if (m[7]) h = (h % 12) + (m[7].toUpperCase() === 'PM' ? 12 : 0);
    const t = new Date(Number(m[3]), month - 1, day, h, Number(m[5]), Number(m[6] || 0)).getTime();
    return Number.isNaN(t) ? null : t;
  }
  const t = Date.parse(str);
  return Number.isNaN(t) ? null : t;
}

/** Most recently recorded entry by recordedAt; ties fall back to the highest index. */
function mostRecent(list: TestEntry[]): TestEntry {
  return [...list].sort((a, b) => {
    const ta = parseRecordedDate(a.recordedAt);
    const tb = parseRecordedDate(b.recordedAt);
    if (ta !== null && tb !== null && ta !== tb) return ta - tb;
    if (ta !== null && tb === null) return 1;
    if (ta === null && tb !== null) return -1;
    return recordingIndex(a.name) - recordingIndex(b.name) || a.name.localeCompare(b.name);
  })[list.length - 1];
}

/**
 * Active baseline rule (same as server.js / build-gh-pages.js):
 * 1. the activeBaseline reported by the viewer or manifest, if present among the recordings
 * 2. settings.baseline if set and present
 * 3. otherwise the most recently recorded recording (FP_* or AwayFL_*)
 */
export function pickActiveBaseline(swf: SwfEntry, recordings: TestEntry[]): TestEntry | null {
  if (recordings.length === 0) return null;
  const byName = (name: unknown) =>
    typeof name === 'string' && name ? recordings.find((t) => t.name === name) ?? null : null;

  const reported = byName(swf.activeBaseline);
  if (reported) return reported;

  const fromSettings = byName(swf.settings?.baseline);
  if (fromSettings) return fromSettings;

  return mostRecent(recordings);
}

export function buildTestRows(swfs: SwfEntry[], tests: TestEntry[]): TestRow[] {
  const bySwf = new Map<string, TestEntry[]>();
  for (const t of tests) {
    const arr = bySwf.get(t.swfId);
    if (arr) arr.push(t);
    else bySwf.set(t.swfId, [t]);
  }
  return swfs
    .map((swf) => {
      const recordings = bySwf.get(swf.id) ?? [];
      const result = pickActiveBaseline(swf, recordings);
      return { swf, result, status: result?.status ?? 'untested', recordings };
    })
    .sort((a, b) => a.swf.name.localeCompare(b.swf.name) || a.swf.id.localeCompare(b.swf.id));
}

export function rowTags(row: TestRow): string[] {
  return row.swf.tags ?? row.result?.tags ?? [];
}

export function countRows(rows: TestRow[]): Counts {
  const counts = emptyCounts();
  for (const r of rows) addStatusToCounts(counts, r.status);
  return counts;
}

export function filterRows(rows: TestRow[], filters: FilterState, includeEmpty: boolean): TestRow[] {
  const terms = parseSearch(filters.q);
  const knownTags: Record<string, boolean> = Object.create(null);
  if (terms.some((term) => term.kind === 'tag' && term.value)) {
    for (const row of rows) {
      for (const tag of rowTags(row)) knownTags[tag.toLowerCase()] = true;
    }
  }
  const knownTagNames = Object.keys(knownTags);
  const matchers = terms
    .filter((term) => term.kind !== 'tag' || term.value !== '')
    .map((term) => ({
      ...term,
      mode: term.kind === 'tag' ? tagTermMode(term.value, knownTagNames) : 'exact',
    }));

  return rows.filter((row) => {
    const { swf, result } = row;
    if (!result && !includeEmpty) return false;
    if (filters.status !== 'all' && row.status !== filters.status) return false;
    const asVersion = swf.meta.asVersion ?? result?.asVersion ?? null;
    if (filters.asVersion !== 'all' && String(asVersion) !== filters.asVersion) return false;

    const tags = rowTags(row);
    if (filters.tags.length > 0) {
      const hit = (tg: string) => tags.includes(tg);
      if (filters.tagMode === 'all' ? !filters.tags.every(hit) : !filters.tags.some(hit)) return false;
    }

    if (matchers.length === 0) return true;
    const name = swf.name.toLowerCase();
    const id = swf.id.toLowerCase();
    return matchers.every((term) => {
      if (term.kind === 'name') return name.includes(term.value) || id.includes(term.value);
      return tags.some((tag) => {
        const lower = tag.toLowerCase();
        return term.mode === 'exact' ? lower === term.value : lower.startsWith(term.value);
      });
    });
  });
}

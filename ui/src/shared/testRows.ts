import {
  Counts,
  FilterState,
  Status,
  SwfEntry,
  TestEntry,
  addStatusToCounts,
  emptyCounts,
} from './types';

/** One row per test (SWF). Its FP and AwayFL recordings are combined into a single result. */
export interface TestRow {
  swf: SwfEntry;
  /** Recording whose result is shown: the latest FP baseline, or the latest AwayFL one if there is no FP baseline. */
  result: TestEntry | null;
  status: Status;
  recordings: TestEntry[];
}

function recordingIndex(name: string): number {
  const m = name.match(/_(\d+)$/);
  return m ? Number(m[1]) : -1;
}

function latest(list: TestEntry[]): TestEntry {
  return [...list].sort(
    (a, b) => recordingIndex(a.name) - recordingIndex(b.name) || a.name.localeCompare(b.name)
  )[list.length - 1];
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
      const fp = recordings.filter((t) => t.recordedWith === 'flashplayer');
      const result = fp.length > 0 ? latest(fp) : recordings.length > 0 ? latest(recordings) : null;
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
  const q = filters.q.trim().toLowerCase();
  const cat = filters.category;
  return rows.filter((row) => {
    const { swf, result } = row;
    if (!result && !includeEmpty) return false;
    if (filters.status !== 'all' && row.status !== filters.status) return false;
    if (cat && swf.category !== cat && !swf.category.startsWith(`${cat}/`)) return false;
    const asVersion = swf.meta.asVersion ?? result?.asVersion ?? null;
    if (filters.asVersion !== 'all' && String(asVersion) !== filters.asVersion) return false;

    const tags = rowTags(row);
    if (filters.tags.length > 0) {
      const hit = (tg: string) => tags.includes(tg);
      if (filters.tagMode === 'all' ? !filters.tags.every(hit) : !filters.tags.some(hit)) return false;
    }

    if (q) {
      const found =
        swf.name.toLowerCase().includes(q) ||
        swf.id.toLowerCase().includes(q) ||
        swf.category.toLowerCase().includes(q) ||
        tags.some((tg) => tg.includes(q)) ||
        Boolean(result?.message && result.message.toLowerCase().includes(q));
      if (!found) return false;
    }
    return true;
  });
}

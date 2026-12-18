import { FilterState, SwfEntry, TestEntry } from './types';

export function filterTests(
  tests: TestEntry[],
  swfMap: Map<string, SwfEntry>,
  filters: FilterState
): TestEntry[] {
  const q = filters.q.trim().toLowerCase();
  const hasQ = q.length > 0;
  const cat = filters.category;
  const catPrefix = cat ? `${cat}/` : '';
  const selectedTags = filters.tags;
  const hasTags = selectedTags.length > 0;

  return tests.filter((t) => {
    if (filters.status !== 'all' && t.status !== filters.status) return false;
    if (cat && t.category !== cat && !t.category.startsWith(catPrefix)) return false;
    if (filters.asVersion !== 'all' && String(t.asVersion) !== filters.asVersion) return false;
    if (filters.recordedWith !== 'all' && t.recordedWith !== filters.recordedWith) return false;

    const itemTags = t.tags ?? swfMap.get(t.swfId)?.tags ?? [];
    if (hasTags) {
      if (filters.tagMode === 'all') {
        for (const reqTag of selectedTags) {
          if (!itemTags.includes(reqTag)) return false;
        }
      } else {
        let matched = false;
        for (const reqTag of selectedTags) {
          if (itemTags.includes(reqTag)) {
            matched = true;
            break;
          }
        }
        if (!matched) return false;
      }
    }

    if (hasQ) {
      const swfName = swfMap.get(t.swfId)?.name ?? '';
      const tagHit = itemTags.some((tg) => tg.includes(q));
      if (
        !tagHit &&
        !t.id.toLowerCase().includes(q) &&
        !swfName.toLowerCase().includes(q) &&
        !t.category.toLowerCase().includes(q) &&
        !(t.message && t.message.toLowerCase().includes(q))
      ) {
        return false;
      }
    }
    return true;
  });
}

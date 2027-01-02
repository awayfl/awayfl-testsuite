import { TagEntry } from './types';

export interface SearchTerm {
  raw: string;
  kind: 'tag' | 'name';
  value: string;
}

export const MAX_TAG_SUGGESTIONS = 12;

/** #tag matches tags; every other whitespace-separated term matches test names or ids. */
export function parseSearch(query: string): SearchTerm[] {
  const trimmed = query.trim();
  if (!trimmed) return [];
  return trimmed.split(/\s+/).map((raw) =>
    raw.startsWith('#')
      ? { raw, kind: 'tag' as const, value: raw.slice(1).toLowerCase() }
      : { raw, kind: 'name' as const, value: raw.toLowerCase() },
  );
}

export type TagTermMode = 'any' | 'exact' | 'prefix' | 'unknown';

export function tagTermMode(value: string, knownTags: Iterable<string>): TagTermMode {
  let prefix = false;
  if (!value) return 'any';
  for (const tag of knownTags) {
    const lower = tag.toLowerCase();
    if (lower === value) return 'exact';
    if (lower.startsWith(value)) prefix = true;
  }
  return prefix ? 'prefix' : 'unknown';
}

const isSpace = (ch: string | undefined) => ch !== undefined && /\s/.test(ch);

/** The whole term at the caret, including when the caret is at either end of that term. */
export function termAtCaret(query: string, caret: number): { start: number; end: number; text: string } {
  const pos = Math.max(0, Math.min(caret, query.length));
  let start = pos;
  let end = pos;
  while (start > 0 && !isSpace(query[start - 1])) start--;
  while (end < query.length && !isSpace(query[end])) end++;
  return { start, end, text: query.slice(start, end) };
}

export function replaceTermWithTag(query: string, caret: number, tag: string): { query: string; caret: number } {
  const term = termAtCaret(query, caret);
  const before = query.slice(0, term.start);
  const after = query.slice(isSpace(query[term.end]) ? term.end + 1 : term.end);
  const head = before + '#' + tag + ' ';
  return { query: head + after, caret: head.length };
}

export function suggestTags(tags: TagEntry[], currentTerm: string, excluded: string[] = []): TagEntry[] {
  if (!currentTerm) return [];
  const needle = (currentTerm.startsWith('#') ? currentTerm.slice(1) : currentTerm).toLowerCase();
  const used = excluded.map((t) => t.toLowerCase());
  const ranked: { tag: TagEntry; rank: number }[] = [];

  for (const tag of tags) {
    const name = tag.name.toLowerCase();
    if (used.includes(name)) continue;
    let rank: number;
    if (!needle) rank = 0;
    else if (name === needle) rank = 0;
    else if (name.startsWith(needle)) rank = 1;
    else if (name.includes(needle)) rank = 2;
    else continue;
    ranked.push({ tag, rank });
  }

  ranked.sort(
    (a, b) =>
      a.rank - b.rank ||
      b.tag.counts.total - a.tag.counts.total ||
      a.tag.name.localeCompare(b.tag.name),
  );
  return ranked.slice(0, MAX_TAG_SUGGESTIONS).map((r) => r.tag);
}

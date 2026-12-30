import { FilterState, InspectorTab, Selection, Status, normalizeTagSlug } from './types';

export interface UrlState {
  filters: FilterState;
  selection: Selection;
  tab: InspectorTab;
}

const VALID_STATUS = new Set(['all', 'passed', 'failed', 'error', 'untested']);
const VALID_AS = new Set(['all', '2', '3']);
const VALID_REC = new Set(['all', 'awayfl', 'flashplayer']);
const VALID_TAB = new Set(['overview', 'traces', 'snapshots', 'properties', 'history', 'source']);
const VALID_TAG_MODE = new Set(['any', 'all']);

export const DEFAULT_FILTERS: FilterState = {
  q: '',
  status: 'all',
  asVersion: 'all',
  recordedWith: 'all',
  tags: [],
  tagMode: 'any',
};

export function readUrlState(): UrlState {
  const hash = window.location.hash.startsWith('#')
    ? window.location.hash.slice(1)
    : window.location.hash;
  const params = new URLSearchParams(hash);

  const rawStatus = params.get('status') || 'all';
  const rawAs = params.get('as') || 'all';
  const rawRec = params.get('recorder') || 'all';
  const rawTabParam = params.get('tab') || 'overview';
  // 'settings' is the old name of the Properties tab
  const rawTab = rawTabParam === 'settings' ? 'properties' : rawTabParam;
  const rawTagMode = params.get('tagMode') || 'any';
  const rawTags = params.get('tags') || '';

  const tags = rawTags
    ? Array.from(new Set(rawTags.split(',').map(normalizeTagSlug).filter(Boolean)))
    : [];

  const filters: FilterState = {
    q: params.get('q') || '',
    status: (VALID_STATUS.has(rawStatus) ? rawStatus : 'all') as Status | 'all',
    asVersion: (VALID_AS.has(rawAs) ? rawAs : 'all') as 'all' | '2' | '3',
    recordedWith: (VALID_REC.has(rawRec) ? rawRec : 'all') as 'all' | 'awayfl' | 'flashplayer',
    tags,
    tagMode: (VALID_TAG_MODE.has(rawTagMode) ? rawTagMode : 'any') as 'any' | 'all',
  };

  let selection: Selection = null;
  const selTest = params.get('test');
  const selSwf = params.get('swf');
  if (selTest) {
    selection = { kind: 'test', id: selTest };
  } else if (selSwf) {
    selection = { kind: 'swf', id: selSwf };
  }

  const tab = (VALID_TAB.has(rawTab) ? rawTab : 'overview') as InspectorTab;

  return { filters, selection, tab };
}

export function buildUrlHash(state: UrlState): string {
  const params = new URLSearchParams();
  if (state.filters.q) params.set('q', state.filters.q);
  if (state.filters.status !== 'all') params.set('status', state.filters.status);
  if (state.filters.asVersion !== 'all') params.set('as', state.filters.asVersion);
  if (state.filters.recordedWith !== 'all') params.set('recorder', state.filters.recordedWith);
  if (state.filters.tags.length > 0) {
    params.set('tags', state.filters.tags.join(','));
    if (state.filters.tagMode !== 'any') params.set('tagMode', state.filters.tagMode);
  }
  if (state.selection?.kind === 'test') params.set('test', state.selection.id);
  if (state.selection?.kind === 'swf') params.set('swf', state.selection.id);
  if (state.tab !== 'overview') params.set('tab', state.tab);

  const str = params.toString();
  return str ? `#${str}` : '';
}

export function writeUrlState(state: UrlState, mode: 'replace' | 'push' = 'replace', historyState: unknown = null): void {
  const nextHash = buildUrlHash(state);
  if (mode === 'replace' && window.location.hash === nextHash) {
    // keep history.state in sync even when the hash is unchanged
    window.history.replaceState(historyState, '', window.location.href);
    return;
  }
  const url = nextHash || window.location.pathname + window.location.search;
  if (mode === 'push') {
    window.history.pushState(historyState, '', url);
  } else {
    window.history.replaceState(historyState, '', url);
  }
}

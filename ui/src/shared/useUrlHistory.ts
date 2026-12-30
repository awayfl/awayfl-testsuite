import { useCallback, useEffect, useRef } from 'react';
import { FilterState, InspectorTab, Selection } from './types';
import { UrlState, buildUrlHash, readUrlState, writeUrlState } from './urlState';

// stored in history.state for every entry this app creates
export interface NavHistoryState {
  awayflNav: true;
  selection: Selection;
  tab: InspectorTab;
  mobileDetail: boolean;
  // how many entries back the mobile list view is; 0 when there is none (e.g. deep link)
  stepsToList: number;
}

function sameSelection(a: Selection, b: Selection): boolean {
  if (!a || !b) return !a && !b;
  return a.kind === b.kind && a.id === b.id;
}

function readNavState(): NavHistoryState | null {
  const s = window.history.state as NavHistoryState | null;
  return s && s.awayflNav ? s : null;
}

function makeNavState(selection: Selection, tab: InspectorTab, isNarrow: boolean, stepsToList: number): NavHistoryState {
  return { awayflNav: true, selection, tab, mobileDetail: isNarrow && selection !== null, stepsToList };
}

/**
 * Keeps filters, selection and tab in the URL hash and in browser history.
 * Changing the selected test/SWF or the tab pushes a history entry, so Back/Forward
 * step through previously viewed tests, tabs and (on mobile) the list view.
 * Filter changes only replace the current entry.
 */
export function useUrlHistory(
  filters: FilterState,
  selection: Selection,
  tab: InspectorTab,
  isNarrow: boolean,
  applyUrlState: (next: UrlState) => void,
) {
  const applyRef = useRef(applyUrlState);
  applyRef.current = applyUrlState;
  // hash written or restored by us; a hashchange to the same hash is our own doing
  const knownHash = useRef<string | null>(null);
  // set when Back/Forward restored the state, so the write effect doesn't push it again
  const restored = useRef<{ selection: Selection; tab: InspectorTab } | null>(null);
  const forceReplace = useRef(false);
  const lastNav = useRef<{ selection: Selection; tab: InspectorTab } | null>(null);

  useEffect(() => {
    const restore = () => {
      const next = readUrlState();
      knownHash.current = window.location.hash;
      restored.current = { selection: next.selection, tab: next.tab };
      applyRef.current(next);
    };
    const onPop = () => restore();
    const onHash = () => {
      if (window.location.hash === knownHash.current) return;
      restore();
    };
    window.addEventListener('popstate', onPop);
    window.addEventListener('hashchange', onHash);
    return () => {
      window.removeEventListener('popstate', onPop);
      window.removeEventListener('hashchange', onHash);
    };
  }, []);

  useEffect(() => {
    const urlState: UrlState = { filters, selection, tab };
    const current = readNavState();

    if (lastNav.current === null) {
      // initial load: never add an entry
      lastNav.current = { selection, tab };
      knownHash.current = buildUrlHash(urlState);
      writeUrlState(urlState, 'replace', makeNavState(selection, tab, isNarrow, 0));
      return;
    }

    const r = restored.current;
    if (r) {
      restored.current = null;
      if (sameSelection(r.selection, selection) && r.tab === tab) {
        lastNav.current = { selection, tab };
        return;
      }
    }

    const navChanged =
      !sameSelection(lastNav.current.selection, selection) || lastNav.current.tab !== tab;

    if (!navChanged || forceReplace.current) {
      forceReplace.current = false;
      const steps = selection ? current?.stepsToList ?? 0 : 0;
      knownHash.current = buildUrlHash(urlState);
      writeUrlState(urlState, 'replace', makeNavState(selection, tab, isNarrow, steps));
      lastNav.current = { selection, tab };
      return;
    }

    let stepsToList = 0;
    if (selection) {
      if (!lastNav.current.selection) {
        // opened from the list, which is the previous entry
        stepsToList = 1;
      } else {
        const prev = current?.stepsToList ?? 0;
        stepsToList = prev > 0 ? prev + 1 : 0;
      }
    }
    lastNav.current = { selection, tab };
    knownHash.current = buildUrlHash(urlState);
    writeUrlState(urlState, 'push', makeNavState(selection, tab, isNarrow, stepsToList));
  }, [filters, selection, tab, isNarrow]);

  // mobile "show list": go back to the list entry when it is in our history,
  // otherwise (deep link) replace the current entry so we don't leave the site
  const returnToList = useCallback((clearSelection: () => void) => {
    const current = readNavState();
    const steps = current?.stepsToList ?? 0;
    if (steps > 0) {
      window.history.go(-steps);
      return;
    }
    forceReplace.current = true;
    clearSelection();
  }, []);

  return { returnToList };
}

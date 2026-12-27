import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  RefreshCw,
  Plus,
  Upload,
  Video,
  Play,
  Trash2,
  Copy,
  Wifi,
  WifiOff,
  Sun,
  Moon,
  AlertTriangle,
  Settings,
  Menu,
  X,
  PanelLeftClose,
  PanelLeftOpen,
} from 'lucide-react';
import {
  FilterState,
  HistoryEntry,
  InspectorTab,
  Selection,
  SwfEntry,
  formatAppTitle,
} from '../shared/types';
import { readUrlState, writeUrlState } from '../shared/urlState';
import { useDetailTransition } from '../shared/useDetailTransition';
import { buildTestRows, countRows, filterRows, TestRow } from '../shared/testRows';
import { SummaryBar } from '../shared/components/SummaryBar';
import { FilterBar } from '../shared/components/FilterBar';
import { VirtualTreeList } from '../shared/components/VirtualTreeList';
import { TestInspector } from '../shared/components/TestInspector';
import { SwfInspector } from '../shared/components/SwfInspector';
import { TagOverview } from '../shared/components/TagOverview';
import { PreviewModal } from '../shared/components/PreviewModal';
import {
  NormalizedServerData,
  deleteTestOnServer,
  copySwfToBinOnServer,
  fetchServerAll,
  fetchTestHistory,
  getDefaultApiBase,
  triggerFlashRecorder,
} from './serverAdapter';
import { SettingsEditor } from './SettingsEditor';
import { AddSwfModal } from './AddSwfModal';
import { CreateTestModal } from './CreateTestModal';
import { LocalConfigModal } from './LocalConfigModal';
import { SourceEditor } from './SourceEditor';
import { DevServerMenu } from './DevServerMenu';
import awayflLogoDark from '../shared/assets/awayfl-logo-dark.png';
import awayflLogoLight from '../shared/assets/awayfl-logo-light.png';

/** How long to keep polling after a record/run tab was opened. */
const POLL_WINDOW_MS = 3 * 60 * 1000;
const POLL_INTERVAL_MS = 3000;
const PENDING_KEY = 'awayfl-author-pending-records';

interface BaselineSnapshot {
  baseline: string | null;
  recordedAt: string | null;
  hasResult: boolean;
}

interface BlockedRun {
  swfId: string;
  baseline: string;
  url: string;
}

function readPendingRecords(): Set<string> {
  try {
    const raw = sessionStorage.getItem(PENDING_KEY);
    const arr = raw ? (JSON.parse(raw) as unknown) : [];
    return new Set(Array.isArray(arr) ? arr.filter((x): x is string => typeof x === 'string') : []);
  } catch {
    return new Set();
  }
}

function writePendingRecords(set: Set<string>): void {
  try {
    sessionStorage.setItem(PENDING_KEY, JSON.stringify([...set]));
  } catch {
    // sessionStorage unavailable
  }
}

function snapshotRows(rows: TestRow[]): Map<string, BaselineSnapshot> {
  const map = new Map<string, BaselineSnapshot>();
  for (const row of rows) {
    map.set(row.swf.id, {
      baseline: row.result?.name ?? null,
      recordedAt: row.result?.recordedAt ?? null,
      hasResult: Boolean(row.result && row.result.status !== 'untested'),
    });
  }
  return map;
}

export const AuthorApp: React.FC = () => {
  const initialUrl = useMemo(() => readUrlState(), []);
  const [theme, setTheme] = useState<'dark' | 'light'>(() => {
    const saved = localStorage.getItem('awayfl-ui-theme');
    return saved === 'light' ? 'light' : 'dark';
  });

  const [apiBase, setApiBase] = useState<string>(() => getDefaultApiBase());
  const [serverData, setServerData] = useState<NormalizedServerData | null>(null);
  const [loading, setLoading] = useState(true);
  const [connected, setConnected] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);

  const [filters, setFilters] = useState<FilterState>(initialUrl.filters);
  const [selection, setSelection] = useState<Selection>(initialUrl.selection);
  const [tab, setTab] = useState<InspectorTab>(initialUrl.tab);
  const [preview, setPreview] = useState<{ title: string; url: string } | null>(null);
  const [showAddSwf, setShowAddSwf] = useState(false);
  const [showCreateTest, setShowCreateTest] = useState(false);
  const [showLocalConfig, setShowLocalConfig] = useState(false);
  const [desktopListOpen, setDesktopListOpen] = useState(true);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [pollUntil, setPollUntil] = useState(0);
  const [blockedRuns, setBlockedRuns] = useState<BlockedRun[]>([]);
  const [sourceNotice, setSourceNotice] = useState<{ swfId: string; output: string | null; failed: boolean } | null>(null);

  // baseline tracking for "run a new baseline once"
  const prevSnapshot = useRef<Map<string, BaselineSnapshot> | null>(null);
  const pendingRecords = useRef<Set<string>>(readPendingRecords());
  const autoRunAttempted = useRef<Set<string>>(new Set());
  const inFlight = useRef(false);

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('awayfl-ui-theme', theme);
  }, [theme]);

  useEffect(() => {
    writeUrlState({ filters, selection, tab });
  }, [filters, selection, tab]);

  useEffect(() => {
    const onHash = () => {
      const next = readUrlState();
      setFilters(next.filters);
      setSelection(next.selection);
      setTab(next.tab);
    };
    window.addEventListener('hashchange', onHash);
    return () => window.removeEventListener('hashchange', onHash);
  }, []);

  const showToast = useCallback((msg: string) => {
    setToast(msg);
    window.setTimeout(() => {
      setToast((cur) => (cur === msg ? null : cur));
    }, 4000);
  }, []);

  const refresh = useCallback(
    async (opts?: { quiet?: boolean }) => {
      if (inFlight.current) return;
      inFlight.current = true;
      if (!opts?.quiet) setLoading(true);
      try {
        const data = await fetchServerAll(apiBase);
        setServerData(data);
        setConnected(true);
        setLoadError(null);
      } catch (err) {
        setConnected(false);
        setLoadError(err instanceof Error ? err.message : String(err));
      } finally {
        inFlight.current = false;
        if (!opts?.quiet) setLoading(false);
      }
    },
    [apiBase]
  );

  useEffect(() => {
    prevSnapshot.current = null;
    refresh();
  }, [refresh]);

  // auto refresh when the window gets focus / becomes visible again
  useEffect(() => {
    const onFocus = () => {
      refresh({ quiet: true });
    };
    const onVisible = () => {
      if (document.visibilityState === 'visible') refresh({ quiet: true });
    };
    window.addEventListener('focus', onFocus);
    document.addEventListener('visibilitychange', onVisible);
    return () => {
      window.removeEventListener('focus', onFocus);
      document.removeEventListener('visibilitychange', onVisible);
    };
  }, [refresh]);

  // poll briefly while a record or run tab was opened
  useEffect(() => {
    if (!pollUntil) return;
    const id = window.setInterval(() => {
      if (Date.now() > pollUntil) {
        setPollUntil(0);
        return;
      }
      refresh({ quiet: true });
    }, POLL_INTERVAL_MS);
    return () => window.clearInterval(id);
  }, [pollUntil, refresh]);

  const startPolling = useCallback(() => {
    setPollUntil(Date.now() + POLL_WINDOW_MS);
  }, []);

  const manifest = serverData?.manifest ?? null;

  const swfMap = useMemo(() => {
    const map = new Map<string, SwfEntry>();
    if (manifest) {
      for (const s of manifest.swfs) map.set(s.id, s);
    }
    return map;
  }, [manifest]);

  const rows = useMemo(() => (manifest ? buildTestRows(manifest.swfs, manifest.tests) : []), [manifest]);
  const rowCounts = useMemo(() => countRows(rows), [rows]);
  // authoring also lists SWFs that have no recording yet
  const filteredRows = useMemo(() => filterRows(rows, filters, true), [rows, filters]);

  // one row per SWF; an old "#test=<swf>/<recording>" link selects that SWF's row
  const selectedId =
    selection?.kind === 'swf'
      ? selection.id
      : selection?.kind === 'test'
        ? manifest?.tests.find((t) => t.id === selection.id)?.swfId
        : undefined;
  const selectedRow = selectedId ? rows.find((r) => r.swf.id === selectedId) : undefined;
  const selectedSwf = selectedRow?.swf;

  const activeSelection = selectedRow ? selection : null;
  const { isNarrow, detailOpen, renderedSelection, paneRef, onPaneTransitionEnd } =
    useDetailTransition(activeSelection);

  const displayId =
    renderedSelection?.kind === 'swf'
      ? renderedSelection.id
      : renderedSelection?.kind === 'test'
        ? manifest?.tests.find((t) => t.id === renderedSelection.id)?.swfId
        : undefined;
  const displayRow = displayId ? rows.find((r) => r.swf.id === displayId) : undefined;
  const displaySwf = displayRow?.swf;
  const displayTest = displayRow?.result ?? undefined;

  const listVisible = isNarrow ? !detailOpen : desktopListOpen;
  const handleToggleList = () => {
    if (isNarrow) {
      setSelection(null);
    } else {
      setDesktopListOpen((open) => !open);
    }
  };

  useEffect(() => {
    if (!isNarrow) setMobileMenuOpen(false);
  }, [isNarrow]);

  // committed run history of the selected test
  const [historyState, setHistoryState] = useState<{
    swfId: string;
    entries: HistoryEntry[] | null;
    error: string | null;
  } | null>(null);
  const historySwfId = displayTest?.swfId;
  useEffect(() => {
    if (!historySwfId) return;
    let active = true;
    fetchTestHistory(apiBase, historySwfId)
      .then((h) => {
        if (!active) return;
        setHistoryState({ swfId: historySwfId, entries: h, error: null });
      })
      .catch((err) => {
        if (!active) return;
        const message = err instanceof Error ? err.message : String(err);
        // keep already loaded history for the same test if a background refresh fails
        setHistoryState((prev) =>
          prev && prev.swfId === historySwfId && prev.entries
            ? prev
            : { swfId: historySwfId, entries: null, error: message },
        );
      });
    return () => {
      active = false;
    };
  }, [apiBase, historySwfId, serverData]);
  // only expose history that belongs to the currently selected test (no stale flash while switching)
  const historyCurrent = historySwfId && historyState?.swfId === historySwfId ? historyState : null;
  const history = historyCurrent?.entries ?? null;
  const historyError = historyCurrent?.error ?? null;
  const historyLoading = !!historySwfId && !historyCurrent;

  const builtPlayerUrl = useCallback(
    (swfId: string, test?: string) => {
      if (!serverData) return '';
      const base = serverData.config.awayjsPath;
      const player = serverData.swfPlayers.get(swfId) || 'index';
      const port = serverData.config.port || '8080';
      const testPart = test ? `&test=${encodeURIComponent(test)}` : '';
      return `http://localhost:${base}${player}.html?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}${testPart}&testURL=${encodeURIComponent(player)}`;
    },
    [serverData]
  );

  /**
   * After a new baseline is recorded the viewer no longer writes testData.json, so run the
   * built player once against the active baseline (test=active) to produce its real result.
   * Each (test, baseline, recording time) is attempted at most once, so this never loops.
   */
  useEffect(() => {
    if (!serverData || !manifest) return;
    const current = snapshotRows(rows);
    const prev = prevSnapshot.current;
    prevSnapshot.current = current;
    if (!prev) return; // first load: never auto-run existing tests

    const newlyBlocked: BlockedRun[] = [];
    for (const row of rows) {
      const id = row.swf.id;
      const result = row.result;
      if (!result) continue;
      const before = prev.get(id);
      const pending = pendingRecords.current.has(id);
      const changed =
        !before ||
        before.baseline !== result.name ||
        before.recordedAt !== (result.recordedAt ?? null) ||
        (before.hasResult && result.status === 'untested');

      if (result.status !== 'untested') {
        if (pending && changed) {
          pendingRecords.current.delete(id);
          writePendingRecords(pendingRecords.current);
        }
        continue;
      }
      if (!pending && !changed) continue;

      const key = `${id}|${result.name}|${result.recordedAt ?? ''}`;
      if (autoRunAttempted.current.has(key)) continue;
      autoRunAttempted.current.add(key);
      if (pending) {
        pendingRecords.current.delete(id);
        writePendingRecords(pendingRecords.current);
      }

      const url = builtPlayerUrl(id, 'active');
      const win = window.open(url, '_blank');
      if (win) {
        showToast(`New baseline ${result.name} for ${id}: running it once in the built player.`);
        startPolling();
      } else {
        newlyBlocked.push({ swfId: id, baseline: result.name, url });
      }
    }
    if (newlyBlocked.length > 0) {
      setBlockedRuns((cur) => [
        ...cur.filter((b) => !newlyBlocked.some((n) => n.swfId === b.swfId)),
        ...newlyBlocked,
      ]);
    }
    // drop blocked prompts whose baseline now has a result
    setBlockedRuns((cur) =>
      cur.filter((b) => {
        const row = rows.find((r) => r.swf.id === b.swfId);
        return row?.result && row.result.status === 'untested';
      })
    );
  }, [rows, serverData, manifest, builtPlayerUrl, showToast, startPolling]);

  const markPendingRecord = (swfId: string) => {
    pendingRecords.current.add(swfId);
    writePendingRecords(pendingRecords.current);
    startPolling();
  };

  const openAwayRecord = (swfId: string, useDevServer: boolean) => {
    if (!serverData) return;
    const base = useDevServer ? serverData.config.awayjsWatchPath : serverData.config.awayjsPath;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '8080';
    const url = `http://localhost:${base}${player}.html?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}&testURL=${encodeURIComponent(player)}`;
    const win = window.open(url, '_blank');
    const label = useDevServer ? 'Record Dev Away' : 'Record Away';
    if (!win) {
      showToast(`Popup blocked: allow popups for this page to open ${label}.`);
      return;
    }
    markPendingRecord(swfId);
    showToast(`Opened ${label} for ${swfId}. Results refresh automatically.`);
  };

  const openAwayRunTest = (swfId: string, useDevServer: boolean) => {
    if (!serverData) return;
    const base = useDevServer ? serverData.config.awayjsWatchPath : serverData.config.awayjsPath;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '8080';
    // always run against the active baseline
    const url = `http://localhost:${base}${player}.html?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}&test=active&testURL=${encodeURIComponent(player)}`;
    const win = window.open(url, '_blank');
    const label = useDevServer ? 'Run Dev Test' : 'Run Test';
    if (!win) {
      showToast(`Popup blocked: allow popups for this page to open ${label}.`);
      return;
    }
    startPolling();
    showToast(`${label}: running ${swfId} against its active baseline in the ${useDevServer ? 'dev-server' : 'built'} player. Results refresh automatically.`);
  };

  const handleRecordFP = async (swfId: string) => {
    if (!serverData) return;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '8080';
    try {
      await triggerFlashRecorder(apiBase, swfId, port, player);
      markPendingRecord(swfId);
      showToast(`Launched Flash Player debugger for ${swfId}. Close FP when done; results refresh automatically.`);
    } catch (err) {
      showToast(`FlashRecorder failed: ${err instanceof Error ? err.message : String(err)}`);
    }
  };

  const handleCopySwfToBin = async (swfId: string) => {
    try {
      const res = await copySwfToBinOnServer(apiBase, swfId);
      showToast(res.ok && res.data ? `Copied src/tests/${swfId}.swf to ${res.data.path}.` : `Copy failed: ${res.error}`);
    } catch (err) {
      showToast(`Copy failed: ${err instanceof Error ? err.message : String(err)}`);
    }
  };

  const handleDeleteTest = async (testId: string) => {
    if (!serverData) return;
    const delPath = serverData.deletePaths.get(testId);
    if (!delPath) return;
    if (!window.confirm(`Delete recorded test "${testId}" from disk? This cannot be undone.`)) {
      return;
    }
    try {
      await deleteTestOnServer(apiBase, delPath);
      setSelection(null);
      showToast(`Deleted ${testId}`);
      await refresh();
    } catch (err) {
      showToast(`Delete failed: ${err instanceof Error ? err.message : String(err)}`);
    }
  };

  const runBlocked = (b: BlockedRun) => {
    const win = window.open(b.url, '_blank');
    if (!win) {
      showToast('Popup still blocked: allow popups for this page and try again.');
      return;
    }
    setBlockedRuns((cur) => cur.filter((x) => x.swfId !== b.swfId));
    startPolling();
  };

  const sourceSectionFor = (swfId: string) => (
    <SourceEditor
      apiBase={apiBase}
      swfId={swfId}
      initialOutput={sourceNotice?.swfId === swfId ? sourceNotice.output : null}
      initialOutputFailed={sourceNotice?.swfId === swfId ? sourceNotice.failed : false}
      onBuilt={() => refresh({ quiet: true })}
    />
  );

  const addTagFilter = (tg: string) =>
    setFilters((prev) => ({
      ...prev,
      tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg],
    }));

  return (
    <div className="app-shell">
      <header className="top-header">
        <div className="brand-group">
          <img
            src={theme === 'dark' ? awayflLogoDark : awayflLogoLight}
            alt="AwayFL"
            className="brand-logo"
          />
          <span
            className="brand-title"
            style={{ cursor: 'pointer' }}
            onClick={() => setSelection(null)}
          >
            {formatAppTitle(serverData?.projectName)}
          </span>
          <span className="mode-pill author">Local Authoring</span>
          <span
            className={`mini-badge ${connected ? 'passed' : 'failed'}`}
            style={{ display: 'inline-flex', alignItems: 'center', gap: 4, padding: '2px 7px' }}
            title={`Viewer API: ${apiBase}`}
          >
            {connected ? <Wifi size={11} /> : <WifiOff size={11} />}
            {connected ? apiBase.replace(/^https?:\/\//, '') : 'Disconnected'}
          </span>
        </div>

        <div className="header-actions">
          <div className="header-actions-desktop">
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={() => setShowCreateTest(true)}
              disabled={!connected}
              title="Create a new AS3 test from source and build it"
            >
              <Plus size={13} /> New Test
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => setShowAddSwf(true)}
              disabled={!connected}
              title="Upload an existing compiled SWF"
            >
              <Upload size={13} /> Upload SWF
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => setShowLocalConfig(true)}
              disabled={!connected}
              title="Set the Flash Player debugger and log paths for this machine"
            >
              <Settings size={13} /> Local Settings
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => refresh()}
              disabled={loading}
            >
              <RefreshCw size={13} className={loading ? 'spin' : ''} /> Refresh
            </button>
          </div>
          <button
            type="button"
            className="btn btn-sm mobile-only-btn"
            onClick={() => refresh()}
            disabled={loading}
            title="Refresh"
            aria-label="Refresh"
          >
            <RefreshCw size={13} className={loading ? 'spin' : ''} />
          </button>
          <button
            type="button"
            className="btn btn-sm"
            onClick={() => setTheme((t) => (t === 'dark' ? 'light' : 'dark'))}
            title="Toggle theme"
            aria-label="Toggle theme"
          >
            {theme === 'dark' ? <Sun size={13} /> : <Moon size={13} />}
          </button>
          <button
            type="button"
            className="btn btn-sm mobile-menu-toggle"
            onClick={() => setMobileMenuOpen((v) => !v)}
            aria-expanded={mobileMenuOpen}
            aria-label="Toggle actions menu"
            title="Actions menu"
          >
            {mobileMenuOpen ? <X size={15} /> : <Menu size={15} />}
          </button>
        </div>
      </header>

      {mobileMenuOpen && (
        <div className="mobile-header-menu" role="menu">
          <div className="mobile-header-menu-actions">
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={() => {
                setMobileMenuOpen(false);
                setShowCreateTest(true);
              }}
              disabled={!connected}
            >
              <Plus size={13} /> New Test
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => {
                setMobileMenuOpen(false);
                setShowAddSwf(true);
              }}
              disabled={!connected}
            >
              <Upload size={13} /> Upload SWF
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => {
                setMobileMenuOpen(false);
                setShowLocalConfig(true);
              }}
              disabled={!connected}
            >
              <Settings size={13} /> Local Settings
            </button>
            <button
              type="button"
              className="btn btn-sm"
              onClick={() => {
                setMobileMenuOpen(false);
                refresh();
              }}
              disabled={loading}
            >
              <RefreshCw size={13} className={loading ? 'spin' : ''} /> Refresh
            </button>
          </div>
          <div className="mobile-header-menu-meta">
            <span className="mode-pill author">Local Authoring</span>
            <span className="mono" style={{ fontSize: 11, color: 'var(--text-muted)', overflowWrap: 'anywhere' }}>
              API: {apiBase}
            </span>
          </div>
        </div>
      )}

      {toast && (
        <div
          className="run-banner"
          style={{ background: 'var(--accent-soft)', color: 'var(--text-primary)', borderBottomColor: 'var(--accent)' }}
        >
          <span>{toast}</span>
          <button type="button" className="btn btn-ghost btn-sm" onClick={() => setToast(null)}>
            Dismiss
          </button>
        </div>
      )}

      {blockedRuns.map((b) => (
        <div key={b.swfId} className="run-banner" style={{ borderBottomColor: 'var(--error)' }}>
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}>
            <AlertTriangle size={14} style={{ color: 'var(--error)' }} />
            New baseline <code className="mono">{b.baseline}</code> for <strong>{b.swfId}</strong> has no
            result yet, but the browser blocked opening the built player to run it.
          </span>
          <span style={{ display: 'inline-flex', gap: 6 }}>
            <button type="button" className="btn btn-primary btn-sm" onClick={() => runBlocked(b)}>
              <Play size={13} /> Run Test now
            </button>
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              onClick={() => setBlockedRuns((cur) => cur.filter((x) => x.swfId !== b.swfId))}
            >
              Dismiss
            </button>
          </span>
        </div>
      ))}

      {!manifest ? (
        <div className="empty-state" style={{ flex: 1 }}>
          {loadError ? (
            <>
              <AlertTriangle size={30} style={{ color: 'var(--error)' }} />
              <div style={{ fontSize: 16, fontWeight: 600, color: 'var(--text-primary)' }}>
                Cannot connect to local viewer.js
              </div>
              <div className="mono" style={{ fontSize: 12, color: 'var(--text-muted)' }}>
                {loadError}
              </div>
              <div style={{ display: 'flex', gap: 8, alignItems: 'center', marginTop: 8, flexWrap: 'wrap', justifyContent: 'center', maxWidth: '100%' }}>
                <input
                  type="text"
                  className="text-input mono"
                  value={apiBase}
                  onChange={(e) => {
                    setApiBase(e.target.value);
                    localStorage.setItem('awayfl-author-api', e.target.value);
                  }}
                  style={{ width: '100%', maxWidth: 240 }}
                />
                <button type="button" className="btn btn-primary" onClick={() => refresh()}>
                  Retry
                </button>
              </div>
            </>
          ) : (
            <div>Connecting to {apiBase}…</div>
          )}
        </div>
      ) : (
        <>
          <SummaryBar
            counts={rowCounts}
            swfCount={manifest.summary.swfs}
            activeStatus={filters.status}
            onSelectStatus={(status) => setFilters((prev) => ({ ...prev, status }))}
          />

          <div className={`workspace${detailOpen ? ' detail-open' : ''}${!isNarrow && !desktopListOpen ? ' list-collapsed' : ''}`}>
            <aside className="sidebar" aria-hidden={!listVisible ? true : undefined}>
              <FilterBar
                filters={filters}
                tags={manifest.tags ?? []}
                matchedTests={filteredRows.length}
                totalTests={rows.length}
                onChange={setFilters}
              />
              <VirtualTreeList rows={filteredRows} selectedSwfId={selectedSwf?.id} onSelect={(sel) => { setMobileMenuOpen(false); setSelection(sel); }} />
            </aside>

            <main
              ref={paneRef}
              className="inspector-pane"
              onTransitionEnd={onPaneTransitionEnd}
              aria-hidden={isNarrow && !detailOpen ? true : undefined}
            >
              <div className="list-toggle-bar">
                <button
                  type="button"
                  className="btn btn-sm list-toggle-btn"
                  onClick={handleToggleList}
                  aria-expanded={listVisible}
                  aria-label={listVisible ? 'Hide test list' : 'Show test list'}
                  title={listVisible ? 'Hide test list' : 'Show test list'}
                >
                  {listVisible ? <PanelLeftClose size={15} /> : <PanelLeftOpen size={15} />}
                  <span>{listVisible ? 'Hide list' : 'Show list'}</span>
                </button>
              </div>
              {displayTest && displaySwf ? (
                <TestInspector
                  entry={displayTest}
                  swf={swfMap.get(displayTest.swfId)}
                  detail={serverData?.details.get(displayTest.id) ?? null}
                  history={history}
                  historyLoading={historyLoading}
                  historyError={historyError}
                  loading={false}
                  error={null}
                  tab={tab}
                  onTabChange={setTab}
                  onOpenPreview={(title, url) => setPreview({ title, url })}
                  onSelectTag={addTagFilter}
                  propertiesSection={
                    <SettingsEditor
                      apiBase={apiBase}
                      swfId={displayTest.swfId}
                      initialSettings={displaySwf.settings ?? {}}
                      onSaved={() => refresh({ quiet: true })}
                    />
                  }
                  sourceSection={sourceSectionFor(displayTest.swfId)}
                  extraActions={
                    <>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleRecordFP(displayTest.swfId)}
                        title="Launch Flash Player Debugger to record baseline (overwrites the existing FP recording)"
                      >
                        <Video size={13} /> Record FP
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(displayTest.swfId, false)}
                        title="Record baseline in built AwayFL player (overwrites the existing AwayFL recording)"
                      >
                        <Video size={13} /> Record Away
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRunTest(displayTest.swfId, false)}
                        title="Run the active baseline in the built AwayFL player (bin/)"
                      >
                        <Play size={13} /> Run Test
                      </button>
                      <DevServerMenu
                        onRunDevTest={() => openAwayRunTest(displayTest.swfId, true)}
                        onRecordDevAway={() => openAwayRecord(displayTest.swfId, true)}
                      />
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleCopySwfToBin(displayTest.swfId)}
                        title="Copy src/tests/<name>.swf to bin/tests/<name>.swf for the built player"
                      >
                        <Copy size={13} /> Copy SWF to bin
                      </button>
                      <button
                        type="button"
                        className="btn btn-danger"
                        onClick={() => handleDeleteTest(displayTest.id)}
                        title="Delete this baseline recording"
                      >
                        <Trash2 size={13} /> Delete
                      </button>
                    </>
                  }
                />
              ) : displaySwf ? (
                <SwfInspector
                  swf={displaySwf}
                  onOpenPreview={(title, url) => setPreview({ title, url })}
                  onSelectTag={addTagFilter}
                  extraActions={
                    <>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleRecordFP(displaySwf.id)}
                        title="Launch Flash Player Debugger to record baseline"
                      >
                        <Video size={13} /> Record FP
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(displaySwf.id, false)}
                        title="Record baseline in built AwayFL player"
                      >
                        <Video size={13} /> Record Away
                      </button>
                      <DevServerMenu onRecordDevAway={() => openAwayRecord(displaySwf.id, true)} />
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleCopySwfToBin(displaySwf.id)}
                        title="Copy src/tests/<name>.swf to bin/tests/<name>.swf for the built player"
                      >
                        <Copy size={13} /> Copy SWF to bin
                      </button>
                    </>
                  }
                  sourceSection={sourceSectionFor(displaySwf.id)}
                  settingsSection={
                    <SettingsEditor
                      apiBase={apiBase}
                      swfId={displaySwf.id}
                      initialSettings={displaySwf.settings}
                      onSaved={() => refresh({ quiet: true })}
                    />
                  }
                />
              ) : !isNarrow ? (
                <TagOverview manifest={manifest} onSelectTag={addTagFilter} />
              ) : null}
            </main>
          </div>
        </>
      )}

      {preview && (
        <PreviewModal title={preview.title} url={preview.url} onClose={() => setPreview(null)} />
      )}

      {showLocalConfig && (
        <LocalConfigModal
          apiBase={apiBase}
          onClose={() => setShowLocalConfig(false)}
          onSaved={() => {
            setShowLocalConfig(false);
            showToast('Saved local settings');
          }}
        />
      )}

      {showAddSwf && manifest && (
        <AddSwfModal
          apiBase={apiBase}
          onClose={() => setShowAddSwf(false)}
          onAdded={async (swfId) => {
            setShowAddSwf(false);
            await refresh();
            setSelection({ kind: 'swf', id: swfId });
            showToast(`Added ${swfId}`);
          }}
        />
      )}

      {showCreateTest && manifest && (
        <CreateTestModal
          apiBase={apiBase}
          existingNames={manifest.swfs.map((s) => s.id)}
          onClose={() => setShowCreateTest(false)}
          onCreated={async (swfId, output, buildFailed) => {
            setShowCreateTest(false);
            await refresh();
            setSourceNotice(output ? { swfId, output, failed: buildFailed } : null);
            setSelection({ kind: 'swf', id: swfId });
            setTab('source');
            showToast(buildFailed ? `Created ${swfId}, but the build failed` : `Created ${swfId}`);
          }}
        />
      )}
    </div>
  );
};

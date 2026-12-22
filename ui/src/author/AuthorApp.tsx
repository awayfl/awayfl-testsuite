import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  RefreshCw,
  Plus,
  Video,
  Play,
  Eye,
  Trash2,
  Wifi,
  WifiOff,
  Sun,
  Moon,
  AlertTriangle,
} from 'lucide-react';
import {
  FilterState,
  InspectorTab,
  Selection,
  SwfEntry,
} from '../shared/types';
import { readUrlState, writeUrlState } from '../shared/urlState';
import { buildTestRows, countRows, filterRows } from '../shared/testRows';
import { SummaryBar } from '../shared/components/SummaryBar';
import { FilterBar } from '../shared/components/FilterBar';
import { VirtualTreeList } from '../shared/components/VirtualTreeList';
import { TestInspector } from '../shared/components/TestInspector';
import { SwfInspector } from '../shared/components/SwfInspector';
import { CategoryOverview } from '../shared/components/CategoryOverview';
import { PreviewModal } from '../shared/components/PreviewModal';
import {
  NormalizedServerData,
  deleteTestOnServer,
  fetchServerAll,
  getDefaultApiBase,
  triggerFlashRecorder,
} from './serverAdapter';
import { SettingsEditor } from './SettingsEditor';
import { AddSwfModal } from './AddSwfModal';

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

  const refresh = useCallback(async () => {
    setLoading(true);
    try {
      const data = await fetchServerAll(apiBase);
      setServerData(data);
      setConnected(true);
      setLoadError(null);
    } catch (err) {
      setConnected(false);
      setLoadError(err instanceof Error ? err.message : String(err));
    } finally {
      setLoading(false);
    }
  }, [apiBase]);

  useEffect(() => {
    refresh();
  }, [refresh]);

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
  const selectedTest = selectedRow?.result ?? undefined;

  const openAwayRecord = (swfId: string, useWatch: boolean) => {
    if (!serverData) return;
    const base = useWatch ? serverData.config.awayjsWatchPath : serverData.config.awayjsPath;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '1111';
    const url = `http://localhost:${base}${player}.html?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}&testURL=${encodeURIComponent(player)}`;
    window.open(url, '_blank');
    showToast(`Opened ${useWatch ? 'Away Watch' : 'Record Away'} for ${swfId}. Refresh after recording completes.`);
  };

  const openAwayRunTest = (swfId: string, testName: string, useWatch: boolean) => {
    if (!serverData) return;
    const base = useWatch ? serverData.config.awayjsWatchPath : serverData.config.awayjsPath;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '1111';
    const url = `http://localhost:${base}${player}.html?swf=${encodeURIComponent(swfId)}&port=${encodeURIComponent(port)}&test=${encodeURIComponent(testName)}&testURL=${encodeURIComponent(player)}`;
    window.open(url, '_blank');
    showToast(`Running ${swfId}/${testName} in ${useWatch ? 'dev watch' : 'built'} player. Click Refresh when done.`);
  };

  const handleRecordFP = async (swfId: string) => {
    if (!serverData) return;
    const player = serverData.swfPlayers.get(swfId) || 'index';
    const port = serverData.config.port || '1111';
    try {
      await triggerFlashRecorder(apiBase, swfId, port, player);
      showToast(`Launched Flash Player debugger for ${swfId}. Close FP when done, then click Refresh.`);
    } catch (err) {
      showToast(`FlashRecorder failed: ${err instanceof Error ? err.message : String(err)}`);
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

  return (
    <div className="app-shell">
      <header className="top-header">
        <div className="brand-group">
          <div className="brand-logo">AF</div>
          <span
            className="brand-title"
            style={{ cursor: 'pointer' }}
            onClick={() => setSelection(null)}
          >
            AwayFL TestSuite{serverData ? ` · ${serverData.projectName}` : ''}
          </span>
          <span className="mode-pill author">Local Authoring</span>
          <span
            className={`mini-badge ${connected ? 'passed' : 'failed'}`}
            style={{ display: 'inline-flex', alignItems: 'center', gap: 4, padding: '2px 7px' }}
            title={`TestServer API: ${apiBase}`}
          >
            {connected ? <Wifi size={11} /> : <WifiOff size={11} />}
            {connected ? apiBase.replace(/^https?:\/\//, '') : 'Disconnected'}
          </span>
        </div>

        <div className="header-actions">
          <button
            type="button"
            className="btn btn-primary btn-sm"
            onClick={() => setShowAddSwf(true)}
            disabled={!connected}
          >
            <Plus size={13} /> Add SWF
          </button>
          <button
            type="button"
            className="btn btn-sm"
            onClick={refresh}
            disabled={loading}
          >
            <RefreshCw size={13} className={loading ? 'spin' : ''} /> Refresh
          </button>
          <button
            type="button"
            className="btn btn-sm"
            onClick={() => setTheme((t) => (t === 'dark' ? 'light' : 'dark'))}
            title="Toggle theme"
          >
            {theme === 'dark' ? <Sun size={13} /> : <Moon size={13} />}
          </button>
        </div>
      </header>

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

      {!manifest ? (
        <div className="empty-state" style={{ flex: 1 }}>
          {loadError ? (
            <>
              <AlertTriangle size={30} style={{ color: 'var(--error)' }} />
              <div style={{ fontSize: 16, fontWeight: 600, color: 'var(--text-primary)' }}>
                Cannot connect to local TestServer.js
              </div>
              <div className="mono" style={{ fontSize: 12, color: 'var(--text-muted)' }}>
                {loadError}
              </div>
              <div style={{ display: 'flex', gap: 8, alignItems: 'center', marginTop: 8 }}>
                <input
                  type="text"
                  className="text-input mono"
                  value={apiBase}
                  onChange={(e) => {
                    setApiBase(e.target.value);
                    localStorage.setItem('awayfl-author-api', e.target.value);
                  }}
                  style={{ width: 240 }}
                />
                <button type="button" className="btn btn-primary" onClick={refresh}>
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

          <div className="workspace">
            <aside className="sidebar">
              <FilterBar
                filters={filters}
                categories={manifest.categories}
                tags={manifest.tags ?? []}
                matchedTests={filteredRows.length}
                totalTests={rows.length}
                onChange={setFilters}
              />
              <VirtualTreeList rows={filteredRows} selectedSwfId={selectedSwf?.id} onSelect={setSelection} />
            </aside>

            <main className="inspector-pane">
              {selectedTest ? (
                <TestInspector
                  entry={selectedTest}
                  swf={swfMap.get(selectedTest.swfId)}
                  detail={serverData?.details.get(selectedTest.id) ?? null}
                  loading={false}
                  error={null}
                  tab={tab}
                  onTabChange={setTab}
                  onOpenPreview={(title, url) => setPreview({ title, url })}
                  onSelectTag={(tg) =>
                    setFilters((prev) => ({
                      ...prev,
                      tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg],
                    }))
                  }
                  propertiesSection={
                    <SettingsEditor
                      apiBase={apiBase}
                      swfId={selectedTest.swfId}
                      initialSettings={selectedSwf?.settings ?? {}}
                      onSaved={refresh}
                    />
                  }
                  extraActions={
                    <>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleRecordFP(selectedTest.swfId)}
                        title="Launch Flash Player Debugger to record baseline"
                      >
                        <Video size={13} /> Record FP
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(selectedTest.swfId, false)}
                        title="Record baseline in built AwayFL player"
                      >
                        <Video size={13} /> Record Away
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(selectedTest.swfId, true)}
                        title="Record baseline in dev watch server"
                      >
                        <Eye size={13} /> Away Watch
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRunTest(selectedTest.swfId, selectedTest.name, false)}
                        title="Run test in built AwayFL player"
                      >
                        <Play size={13} /> Run Built
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRunTest(selectedTest.swfId, selectedTest.name, true)}
                        title="Run test in webpack-dev-server watch player"
                      >
                        <Eye size={13} /> Run Watch
                      </button>
                      <button
                        type="button"
                        className="btn btn-danger"
                        onClick={() => handleDeleteTest(selectedTest.id)}
                        title="Delete test recording"
                      >
                        <Trash2 size={13} /> Delete
                      </button>
                    </>
                  }
                />
              ) : selectedSwf ? (
                <SwfInspector
                  swf={selectedSwf}
                  onOpenPreview={(title, url) => setPreview({ title, url })}
                  onSelectTag={(tg) =>
                    setFilters((prev) => ({
                      ...prev,
                      tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg],
                    }))
                  }
                  extraActions={
                    <>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => handleRecordFP(selectedSwf.id)}
                        title="Launch Flash Player Debugger to record baseline"
                      >
                        <Video size={13} /> Record FP
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(selectedSwf.id, false)}
                        title="Record baseline in built AwayFL player"
                      >
                        <Video size={13} /> Record Away
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => openAwayRecord(selectedSwf.id, true)}
                        title="Record baseline in dev watch server"
                      >
                        <Eye size={13} /> Away Watch
                      </button>
                    </>
                  }
                  settingsSection={
                    <SettingsEditor
                      apiBase={apiBase}
                      swfId={selectedSwf.id}
                      initialSettings={selectedSwf.settings}
                      onSaved={refresh}
                    />
                  }
                />
              ) : (
                <CategoryOverview
                  manifest={manifest}
                  onSelectCategory={(catPath) =>
                    setFilters((prev) => ({ ...prev, category: catPath }))
                  }
                />
              )}
            </main>
          </div>
        </>
      )}

      {preview && (
        <PreviewModal title={preview.title} url={preview.url} onClose={() => setPreview(null)} />
      )}

      {showAddSwf && manifest && (
        <AddSwfModal
          apiBase={apiBase}
          existingCategories={manifest.categories.map((c) => c.path)}
          onClose={() => setShowAddSwf(false)}
          onAdded={async (swfId) => {
            setShowAddSwf(false);
            await refresh();
            setSelection({ kind: 'swf', id: swfId });
            showToast(`Added ${swfId}`);
          }}
        />
      )}
    </div>
  );
};

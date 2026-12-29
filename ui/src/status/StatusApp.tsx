import React, { useEffect, useMemo, useState } from 'react';
import {
  GitBranch,
  GitCommit,
  Clock,
  ExternalLink,
  Sun,
  Moon,
  Package,
  AlertTriangle,
  PanelLeftClose,
  PanelLeftOpen,
} from 'lucide-react';
import {
  FilterState,
  InspectorTab,
  Manifest,
  Selection,
  SwfEntry,
  TestDetail,
  formatDuration,
} from '../shared/types';
import { readUrlState, writeUrlState } from '../shared/urlState';
import { useDetailTransition } from '../shared/useDetailTransition';
import { buildTestRows, countRows, filterRows } from '../shared/testRows';
import { SummaryBar } from '../shared/components/SummaryBar';
import { FilterBar } from '../shared/components/FilterBar';
import { VirtualTreeList } from '../shared/components/VirtualTreeList';
import { TestInspector } from '../shared/components/TestInspector';
import { SwfInspector } from '../shared/components/SwfInspector';
import { TagOverview } from '../shared/components/TagOverview';
import { PreviewModal } from '../shared/components/PreviewModal';
import { fetchManifest, fetchTestDetail } from './dataLoader';
import awayflLogoDark from '../shared/assets/awayfl-logo-dark.png';
import awayflLogoLight from '../shared/assets/awayfl-logo-light.png';

// optional w/h so the player wrapper doesn't have to read the SWF header
function sizeParams(swf: SwfEntry | undefined): string {
  const w = swf?.meta.width;
  const h = swf?.meta.height;
  return w && h && w > 0 && h > 0 ? `&w=${w}&h=${h}` : '';
}

export const StatusApp: React.FC = () => {
  const initialUrl = useMemo(() => readUrlState(), []);
  const [theme, setTheme] = useState<'dark' | 'light'>(() => {
    const saved = localStorage.getItem('awayfl-ui-theme');
    return saved === 'light' ? 'light' : 'dark';
  });

  const [manifest, setManifest] = useState<Manifest | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [filters, setFilters] = useState<FilterState>(initialUrl.filters);
  const [selection, setSelection] = useState<Selection>(initialUrl.selection);
  const [tab, setTab] = useState<InspectorTab>(initialUrl.tab);

  const [detail, setDetail] = useState<TestDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState<string | null>(null);
  // which test the loaded detail (and its history) belongs to, so switching tests never shows the previous test's history
  const [detailOwner, setDetailOwner] = useState<string | null>(null);
  const [preview, setPreview] = useState<{ title: string; url: string } | null>(null);
  const [desktopListOpen, setDesktopListOpen] = useState(true);

  useEffect(() => {
    document.documentElement.setAttribute('data-theme', theme);
    localStorage.setItem('awayfl-ui-theme', theme);
  }, [theme]);

  useEffect(() => {
    let active = true;
    const qp = new URLSearchParams(window.location.search);
    const manifestUrl = qp.get('manifest') || './data/manifest.json';

    fetchManifest(manifestUrl)
      .then((m) => {
        if (!active) return;
        setManifest(m);
        setLoadError(null);
      })
      .catch((err) => {
        if (!active) return;
        setLoadError(err instanceof Error ? err.message : String(err));
      });

    return () => {
      active = false;
    };
  }, []);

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

  const swfMap = useMemo(() => {
    const map = new Map<string, SwfEntry>();
    if (manifest) {
      for (const s of manifest.swfs) map.set(s.id, s);
    }
    return map;
  }, [manifest]);

  const rows = useMemo(() => (manifest ? buildTestRows(manifest.swfs, manifest.tests) : []), [manifest]);
  const rowCounts = useMemo(() => countRows(rows), [rows]);
  const filteredRows = useMemo(() => filterRows(rows, filters, false), [rows, filters]);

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
    if (!displayTest) {
      setDetail(null);
      setDetailError(null);
      setDetailLoading(false);
      return;
    }
    let active = true;
    const owner = displayTest.id;
    setDetailLoading(true);
    setDetailError(null);
    fetchTestDetail(displayTest.detail)
      .then((d) => {
        if (!active) return;
        setDetail(d);
        setDetailOwner(owner);
        setDetailLoading(false);
      })
      .catch((err) => {
        if (!active) return;
        setDetail(null);
        setDetailError(err instanceof Error ? err.message : String(err));
        setDetailLoading(false);
      });
    return () => {
      active = false;
    };
  }, [displayTest]);

  if (loadError) {
    return (
      <div className="app-shell">
        <header className="top-header">
          <div className="brand-group">
            <img
            src={theme === 'dark' ? awayflLogoDark : awayflLogoLight}
            alt="AwayFL"
            className="brand-logo"
          />
            <span className="brand-title">Testsuite</span>
            <span className="mode-pill">Public Status</span>
          </div>
        </header>
        <div className="empty-state" style={{ flex: 1 }}>
          <AlertTriangle size={32} style={{ color: 'var(--error)' }} />
          <div style={{ fontSize: 16, fontWeight: 600, color: 'var(--text-primary)' }}>
            Could not load test manifest
          </div>
          <div className="mono" style={{ fontSize: 12, color: 'var(--text-muted)' }}>
            {loadError}
          </div>
          <div style={{ fontSize: 12, maxWidth: 460 }}>
            Expected a v1 static manifest at <code className="mono">./data/manifest.json</code>. For
            local testing, run <code className="mono">yarn export:sample</code> from the project root.
          </div>
        </div>
      </div>
    );
  }

  if (!manifest) {
    return (
      <div className="app-shell">
        <header className="top-header">
          <div className="brand-group">
            <img
            src={theme === 'dark' ? awayflLogoDark : awayflLogoLight}
            alt="AwayFL"
            className="brand-logo"
          />
            <span className="brand-title">Testsuite</span>
            <span className="mode-pill">Public Status</span>
          </div>
        </header>
        <div className="empty-state" style={{ flex: 1 }}>Loading testsuite manifest…</div>
      </div>
    );
  }

  const packagesEntries = Object.entries(manifest.run.packages || {});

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
            Testsuite
          </span>
          <span className="mode-pill">Public Status</span>
        </div>

        <div className="header-actions">
          {manifest.run.url && (
            <a href={manifest.run.url} target="_blank" rel="noreferrer" className="btn btn-sm">
              <ExternalLink size={12} /> CI Run #{manifest.run.id}
            </a>
          )}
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

      <div className="run-banner">
        <div className="run-banner-group">
          <span className="run-meta-item">
            <GitBranch size={13} />
            <strong style={{ color: 'var(--text-primary)' }}>{manifest.run.branch}</strong>
          </span>
          <span className="run-meta-item mono">
            <GitCommit size={13} />
            {manifest.run.commit.slice(0, 8)}
          </span>
          <span className="run-meta-item">
            <Clock size={13} />
            {new Date(manifest.generatedAt).toLocaleString()}
            {manifest.run.durationMs != null && ` (${formatDuration(manifest.run.durationMs)})`}
          </span>
        </div>

        {packagesEntries.length > 0 && (
          <div className="run-banner-group run-banner-packages" style={{ gap: 6 }}>
            <Package size={13} />
            {packagesEntries.slice(0, 6).map(([pkg, ver]) => (
              <span key={pkg} className="pkg-chip" title={`${pkg}@${ver}`}>
                {pkg.replace('@awayfl/', '').replace('@awayjs/', '')}@{ver}
              </span>
            ))}
          </div>
        )}
      </div>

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
          <VirtualTreeList rows={filteredRows} selectedSwfId={selectedSwf?.id} onSelect={setSelection} />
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
          {displayTest ? (
            <TestInspector
              entry={displayTest}
              swf={swfMap.get(displayTest.swfId)}
              detail={detail}
              history={detailOwner === displayTest.id ? detail?.history ?? (detailLoading ? null : []) : null}
              historyLoading={detailOwner !== displayTest.id ? !detailError : detailLoading}
              historyError={detailOwner !== displayTest.id || !detail ? detailError : null}
              loading={detailLoading}
              error={detailError}
              tab={tab === 'source' ? 'overview' : tab}
              onTabChange={setTab}
              onOpenPreview={(title, url) => setPreview({ title, url: url + sizeParams(swfMap.get(displayTest.swfId)) })}
              onSelectTag={(tg) => setFilters((prev) => ({ ...prev, tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg] }))}
            />
          ) : displaySwf ? (
            <SwfInspector
              swf={displaySwf}
              onOpenPreview={(title, url) => setPreview({ title, url: url + sizeParams(swfMap.get(displaySwf.id)) })}
              onSelectTag={(tg) => setFilters((prev) => ({ ...prev, tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg] }))}
            />
          ) : !isNarrow ? (
            <TagOverview
              manifest={manifest}
              onSelectTag={(tg) =>
                setFilters((prev) => ({ ...prev, tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg] }))
              }
            />
          ) : null}
        </main>
      </div>

      {preview && (
        <PreviewModal title={preview.title} url={preview.url} onClose={() => setPreview(null)} />
      )}
    </div>
  );
};

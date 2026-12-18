import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  GitBranch,
  GitCommit,
  Clock,
  ExternalLink,
  Sun,
  Moon,
  Package,
  AlertTriangle,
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
import { filterTests } from '../shared/filterTests';
import { SummaryBar } from '../shared/components/SummaryBar';
import { FilterBar } from '../shared/components/FilterBar';
import { VirtualTreeList } from '../shared/components/VirtualTreeList';
import { TestInspector } from '../shared/components/TestInspector';
import { SwfInspector } from '../shared/components/SwfInspector';
import { CategoryOverview } from '../shared/components/CategoryOverview';
import { PreviewModal } from '../shared/components/PreviewModal';
import { fetchManifest, fetchTestDetail } from './dataLoader';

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
  const [collapsedSet, setCollapsedSet] = useState<Set<string>>(() => new Set());

  const [detail, setDetail] = useState<TestDetail | null>(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState<string | null>(null);
  const [preview, setPreview] = useState<{ title: string; url: string } | null>(null);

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

  const testMap = useMemo(() => {
    const map = new Map<string, Manifest['tests'][number]>();
    if (manifest) {
      for (const t of manifest.tests) map.set(t.id, t);
    }
    return map;
  }, [manifest]);

  const filteredTests = useMemo(() => {
    if (!manifest) return [];
    return filterTests(manifest.tests, swfMap, filters);
  }, [manifest, swfMap, filters]);

  const selectedTest = selection?.kind === 'test' ? testMap.get(selection.id) : undefined;
  const selectedSwf = selection?.kind === 'swf' ? swfMap.get(selection.id) : undefined;

  useEffect(() => {
    if (!selectedTest) {
      setDetail(null);
      setDetailError(null);
      setDetailLoading(false);
      return;
    }
    let active = true;
    setDetailLoading(true);
    setDetailError(null);
    fetchTestDetail(selectedTest.detail)
      .then((d) => {
        if (!active) return;
        setDetail(d);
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
  }, [selectedTest]);

  const onToggleCollapse = useCallback((key: string) => {
    setCollapsedSet((prev) => {
      const next = new Set(prev);
      if (next.has(key)) next.delete(key);
      else next.add(key);
      return next;
    });
  }, []);

  const onExpandAll = useCallback(() => {
    setCollapsedSet(new Set());
  }, []);

  const onCollapseAll = useCallback(() => {
    if (!manifest) return;
    const next = new Set<string>();
    for (const c of manifest.categories) next.add(`cat:${c.path}`);
    setCollapsedSet(next);
  }, [manifest]);

  if (loadError) {
    return (
      <div className="app-shell">
        <header className="top-header">
          <div className="brand-group">
            <div className="brand-logo">AF</div>
            <span className="brand-title">AwayFL TestSuite</span>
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
            local testing, run <code className="mono">npm run export:sample</code> inside{' '}
            <code className="mono">ui/</code>.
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
            <div className="brand-logo">AF</div>
            <span className="brand-title">AwayFL TestSuite</span>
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
          <div className="brand-logo">AF</div>
          <span
            className="brand-title"
            style={{ cursor: 'pointer' }}
            onClick={() => setSelection(null)}
          >
            AwayFL TestSuite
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
          <div className="run-banner-group" style={{ gap: 6 }}>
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
        counts={manifest.summary}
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
            matchedTests={filteredTests.length}
            totalTests={manifest.tests.length}
            onChange={setFilters}
            onExpandAll={onExpandAll}
            onCollapseAll={onCollapseAll}
          />
          <VirtualTreeList
            swfs={manifest.swfs}
            tests={filteredTests}
            filters={filters}
            selection={selection}
            collapsedSet={collapsedSet}
            onToggleCollapse={onToggleCollapse}
            onSelect={setSelection}
          />
        </aside>

        <main className="inspector-pane">
          {selectedTest ? (
            <TestInspector
              entry={selectedTest}
              swf={swfMap.get(selectedTest.swfId)}
              detail={detail}
              loading={detailLoading}
              error={detailError}
              tab={tab}
              onTabChange={setTab}
              onOpenPreview={(title, url) => setPreview({ title, url })}
              onSelectSwf={(swfId) => setSelection({ kind: 'swf', id: swfId })}
              onSelectTag={(tg) => setFilters((prev) => ({ ...prev, tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg] }))}
            />
          ) : selectedSwf ? (
            <SwfInspector
              swf={selectedSwf}
              tests={manifest.tests.filter((t) => t.swfId === selectedSwf.id)}
              onSelectTest={(id) => setSelection({ kind: 'test', id })}
              onOpenPreview={(title, url) => setPreview({ title, url })}
              onSelectTag={(tg) => setFilters((prev) => ({ ...prev, tags: prev.tags.includes(tg) ? prev.tags : [...prev.tags, tg] }))}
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

      {preview && (
        <PreviewModal title={preview.title} url={preview.url} onClose={() => setPreview(null)} />
      )}
    </div>
  );
};

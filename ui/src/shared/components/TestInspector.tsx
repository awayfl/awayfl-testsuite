import React from 'react';
import {
  Play,
  ExternalLink,
  AlertCircle,
  FileText,
  Image as ImageIcon,
  Sliders,
  LayoutDashboard,
  FileCode2,
  History,
} from 'lucide-react';
import {
  InspectorTab,
  SwfEntry,
  TestDetail,
  TestEntry,
  formatDuration,
} from '../types';
import { StatusBadge } from './StatusBadge';
import { SwfMetaTable } from './SwfMetaTable';
import { TraceDiffViewer } from './TraceDiffViewer';
import { SnapshotDiffViewer } from './SnapshotDiffViewer';
import { HistoryView } from './HistoryView';
import { HistoryEntry } from '../types';

interface TestInspectorProps {
  entry: TestEntry;
  swf: SwfEntry | undefined;
  detail: TestDetail | null;
  loading: boolean;
  error: string | null;
  tab: InspectorTab;
  onTabChange: (tab: InspectorTab) => void;
  onOpenPreview: (title: string, url: string) => void;
  onSelectTag?: (tag: string) => void;
  extraActions?: React.ReactNode;
  /** Authoring editor shown in the Properties tab instead of the read-only table. */
  propertiesSection?: React.ReactNode;
  /** Authoring source editor; when given, a Source tab is shown. */
  sourceSection?: React.ReactNode;
  /** Committed run history from git, shown in the History tab. */
  history?: HistoryEntry[] | null;
  historyLoading?: boolean;
  historyError?: string | null;
}

export const TestInspector: React.FC<TestInspectorProps> = ({
  entry,
  swf,
  detail,
  loading,
  error,
  tab,
  onTabChange,
  onOpenPreview,
  onSelectTag,
  extraActions,
  propertiesSection,
  sourceSection,
  history = null,
  historyLoading = false,
  historyError = null,
}) => {
  const settings = detail?.settings ?? swf?.settings ?? {};
  const previewUrl = detail?.preview || entry.preview;

  return (
    <div className="inspector-inner">
      <div className="inspector-header">
        <div className="inspector-title-group">
          <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
            <h2>{swf?.name ?? entry.swfId}</h2>
            <StatusBadge status={entry.status} />
            {entry.asVersion && (
              <span className={`mini-badge as${entry.asVersion}`}>AS{entry.asVersion}</span>
            )}
            {(entry.tags ?? swf?.tags ?? []).map((tg) => (
              <button
                key={tg}
                type="button"
                className="chip"
                style={{ padding: '2px 7px', fontSize: 11 }}
                onClick={() => onSelectTag?.(tg)}
                title={`Filter by tag #${tg}`}
              >
                #{tg}
              </button>
            ))}
          </div>
        </div>

        <div className="inspector-actions">
          <button
            type="button"
            className="btn btn-primary"
            onClick={() => onOpenPreview(`${swf?.name ?? entry.swfId} — Preview`, previewUrl)}
          >
            <Play size={13} /> Preview SWF
          </button>
          <a href={previewUrl} target="_blank" rel="noreferrer" className="btn" title="Open preview in new tab">
            <ExternalLink size={13} />
          </a>
          {extraActions}
        </div>
      </div>

      {(entry.message || detail?.message) && entry.status !== 'passed' && (
        <div className={`alert-banner ${entry.status === 'error' ? 'error' : ''}`}>
          <AlertCircle size={16} style={{ flexShrink: 0, marginTop: 1 }} />
          <div>
            <strong>{entry.status === 'error' ? 'Execution Error:' : 'Failure Reason:'}</strong>{' '}
            <span className="mono">{detail?.message || entry.message}</span>
          </div>
        </div>
      )}

      {error && !(tab === 'history' && historyError) && (
        <div className="alert-banner error">
          <AlertCircle size={16} style={{ flexShrink: 0 }} />
          <div>Failed to load test detail: {error}</div>
        </div>
      )}

      <div className="tabs">
        <button
          type="button"
          className={`tab-btn ${tab === 'overview' ? 'active' : ''}`}
          onClick={() => onTabChange('overview')}
        >
          <LayoutDashboard size={14} /> Overview
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'traces' ? 'active' : ''}`}
          onClick={() => onTabChange('traces')}
        >
          <FileText size={14} /> Trace Diff ({entry.frames.recorded})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'snapshots' ? 'active' : ''}`}
          onClick={() => onTabChange('snapshots')}
        >
          <ImageIcon size={14} /> Snapshots ({detail?.snapshots.length ?? entry.snapshots.total})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'properties' ? 'active' : ''}`}
          onClick={() => onTabChange('properties')}
        >
          <Sliders size={14} /> Properties
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'history' ? 'active' : ''}`}
          onClick={() => onTabChange('history')}
        >
          <History size={14} /> History{history ? ` (${history.length})` : ''}
        </button>
        {sourceSection && (
          <button
            type="button"
            className={`tab-btn ${tab === 'source' ? 'active' : ''}`}
            onClick={() => onTabChange('source')}
          >
            <FileCode2 size={14} /> Source
          </button>
        )}
      </div>

      {tab === 'source' && sourceSection ? (
        sourceSection
      ) : tab === 'history' ? (
        <HistoryView history={history} loading={historyLoading} error={historyError} />
      ) : loading && !detail ? (
        <div className="card">
          <div className="card-body" style={{ color: 'var(--text-muted)', padding: 32, textAlign: 'center' }}>
            Loading test details…
          </div>
        </div>
      ) : (
        <>
          {tab === 'overview' && (
            <>
              <div className="meta-grid">
                <div className="kv-card">
                  <h4>Recorded Baseline</h4>
                  <div className="kv-row">
                    <span className="k">Recording</span>
                    <span className="v mono">{entry.name}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Player</span>
                    <span className="v">{detail?.recorded.player ?? entry.recordedWith}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Recorded At</span>
                    <span className="v">{detail?.recorded.date ?? entry.recordedAt ?? '—'}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Duration</span>
                    <span className="v">{formatDuration(detail?.recorded.durationMs)}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Frames</span>
                    <span className="v">{entry.frames.recorded}</span>
                  </div>
                </div>

                <div className="kv-card">
                  <h4>Latest Test Run</h4>
                  <div className="kv-row">
                    <span className="k">Player</span>
                    <span className="v">{detail?.tested?.player ?? '—'}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Tested At</span>
                    <span className="v">{detail?.tested?.date ?? entry.testedAt ?? '—'}</span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Duration</span>
                    <span className="v">
                      {formatDuration(detail?.tested?.durationMs ?? entry.durationMs)}
                    </span>
                  </div>
                  <div className="kv-row">
                    <span className="k">Frames</span>
                    <span className="v">{entry.frames.tested ?? '—'}</span>
                  </div>
                </div>
              </div>

              <div className="card">
                <div className="card-header">SWF Metadata Comparison</div>
                <SwfMetaTable
                  header={detail?.swfInfos.header ?? null}
                  recorded={detail?.swfInfos.recorded ?? null}
                  tested={detail?.swfInfos.tested ?? null}
                />
              </div>

              {detail && (
                <TraceDiffViewer
                  frames={detail.frames}
                  recordedFrameCount={entry.frames.recorded}
                  testedFrameCount={entry.frames.tested}
                />
              )}

              {detail && detail.snapshots.length > 0 && (
                <SnapshotDiffViewer snapshots={detail.snapshots} />
              )}
            </>
          )}

          {tab === 'traces' && detail && (
            <TraceDiffViewer
              frames={detail.frames}
              recordedFrameCount={entry.frames.recorded}
              testedFrameCount={entry.frames.tested}
            />
          )}

          {tab === 'snapshots' && detail && (
            <SnapshotDiffViewer snapshots={detail.snapshots} />
          )}

          {tab === 'properties' && (propertiesSection ?? (
            <div className="card">
              <div className="card-header">Properties</div>
              <div className="table-scroll">
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Property</th>
                    <th>Value</th>
                  </tr>
                </thead>
                <tbody>
                  {Object.keys(settings).length === 0 ? (
                    <tr>
                      <td colSpan={2} style={{ color: 'var(--text-muted)' }}>
                        No properties recorded.
                      </td>
                    </tr>
                  ) : (
                    Object.entries(settings).map(([k, v]) => (
                      <tr key={k}>
                        <td className="mono">{k}</td>
                        <td className="mono">{String(v)}</td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
              </div>
            </div>
          ))}
        </>
      )}
    </div>
  );
};

import React from 'react';
import { Play, ExternalLink, FileCode2 } from 'lucide-react';
import {
  SwfEntry,
  TestEntry,
  formatBytes,
  formatCategoryLabel,
} from '../types';
import { StatusBadge } from './StatusBadge';

interface SwfInspectorProps {
  swf: SwfEntry;
  tests: TestEntry[];
  onSelectTest: (testId: string) => void;
  onOpenPreview: (title: string, url: string) => void;
  onSelectTag?: (tag: string) => void;
  extraActions?: React.ReactNode;
  settingsSection?: React.ReactNode;
}

export const SwfInspector: React.FC<SwfInspectorProps> = ({
  swf,
  tests,
  onSelectTest,
  onOpenPreview,
  onSelectTag,
  extraActions,
  settingsSection,
}) => {
  return (
    <div className="inspector-inner">
      <div className="inspector-header">
        <div className="inspector-title-group">
          <div className="breadcrumb">
            <span>{formatCategoryLabel(swf.category)}</span>
            <span className="mono" style={{ opacity: 0.7 }}>({swf.category})</span>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
            <FileCode2 size={20} style={{ color: 'var(--accent)' }} />
            <h2>{swf.name}</h2>
            {swf.meta.asVersion && (
              <span className={`mini-badge as${swf.meta.asVersion}`}>AS{swf.meta.asVersion}</span>
            )}
            {(swf.tags ?? []).map((tg) => (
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
            onClick={() => onOpenPreview(`${swf.name} — Preview`, swf.preview)}
          >
            <Play size={13} /> Preview SWF
          </button>
          <a href={swf.preview} target="_blank" rel="noreferrer" className="btn" title="Open in new tab">
            <ExternalLink size={13} />
          </a>
          {extraActions}
        </div>
      </div>

      <div className="meta-grid">
        <div className="kv-card">
          <h4>SWF Header Metadata</h4>
          <div className="kv-row">
            <span className="k">ActionScript</span>
            <span className="v">{swf.meta.asVersion ? `AS${swf.meta.asVersion}` : '—'}</span>
          </div>
          <div className="kv-row">
            <span className="k">SWF Version</span>
            <span className="v">{swf.meta.swfVersion ?? '—'}</span>
          </div>
          <div className="kv-row">
            <span className="k">Frame Rate</span>
            <span className="v">{swf.meta.frameRate ? `${swf.meta.frameRate} fps` : '—'}</span>
          </div>
          <div className="kv-row">
            <span className="k">Stage Size</span>
            <span className="v">
              {swf.meta.width && swf.meta.height ? `${swf.meta.width} × ${swf.meta.height}` : '—'}
            </span>
          </div>
          <div className="kv-row">
            <span className="k">File Size</span>
            <span className="v">{formatBytes(swf.swfBytes)}</span>
          </div>
        </div>

        <div className="kv-card">
          <h4>Test Summary</h4>
          <div className="kv-row">
            <span className="k">Total Recordings</span>
            <span className="v">{swf.counts.total}</span>
          </div>
          <div className="kv-row">
            <span className="k">Passed</span>
            <span className="v" style={{ color: 'var(--passed)' }}>{swf.counts.passed}</span>
          </div>
          <div className="kv-row">
            <span className="k">Failed</span>
            <span className="v" style={{ color: 'var(--failed)' }}>{swf.counts.failed}</span>
          </div>
          <div className="kv-row">
            <span className="k">Errors / Untested</span>
            <span className="v">
              {swf.counts.error} / {swf.counts.untested}
            </span>
          </div>
        </div>
      </div>

      <div className="card">
        <div className="card-header">Recorded Tests ({tests.length})</div>
        {tests.length === 0 ? (
          <div className="card-body" style={{ color: 'var(--text-muted)', textAlign: 'center', padding: 24 }}>
            No recorded tests yet for this SWF.
          </div>
        ) : (
          <table className="data-table">
            <thead>
              <tr>
                <th>Test</th>
                <th>Status</th>
                <th>Recorder</th>
                <th>Frames</th>
                <th>Message</th>
              </tr>
            </thead>
            <tbody>
              {tests.map((t) => (
                <tr
                  key={t.id}
                  onClick={() => onSelectTest(t.id)}
                  style={{ cursor: 'pointer' }}
                >
                  <td className="mono" style={{ fontWeight: 600, color: 'var(--accent-hover)' }}>
                    {t.name}
                  </td>
                  <td>
                    <StatusBadge status={t.status} />
                  </td>
                  <td className="mono">{t.recordedWith}</td>
                  <td className="mono">
                    {t.frames.recorded} / {t.frames.tested ?? '—'}
                  </td>
                  <td style={{ color: 'var(--text-secondary)' }}>{t.message ?? '—'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {settingsSection ?? (
        <div className="card">
          <div className="card-header">Merged SWF Settings</div>
          <table className="data-table">
            <thead>
              <tr>
                <th>Setting</th>
                <th>Value</th>
              </tr>
            </thead>
            <tbody>
              {Object.entries(swf.settings).map(([k, v]) => (
                <tr key={k}>
                  <td className="mono">{k}</td>
                  <td className="mono">{String(v)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
};

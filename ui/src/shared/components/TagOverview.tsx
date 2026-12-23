import React from 'react';
import { Tag } from 'lucide-react';
import { Manifest } from '../types';

interface TagOverviewProps {
  manifest: Manifest;
  onSelectTag: (tag: string) => void;
}

/** Landing view when no test is selected: AS version summary and tag breakdown. */
export const TagOverview: React.FC<TagOverviewProps> = ({ manifest, onSelectTag }) => {
  const as2 = manifest.summary.byAsVersion?.['2'];
  const as3 = manifest.summary.byAsVersion?.['3'];
  const tags = manifest.tags ?? [];

  return (
    <div className="inspector-inner">
      <div className="inspector-header">
        <div className="inspector-title-group">
          <h2>Suite Overview</h2>
          <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>
            Select a test from the list, or pick a tag to filter.
          </div>
        </div>
      </div>

      <div className="meta-grid">
        <div className="kv-card">
          <h4>ActionScript 2 (AVM1)</h4>
          <div className="kv-row">
            <span className="k">Total Tests</span>
            <span className="v">{as2?.total ?? 0}</span>
          </div>
          <div className="kv-row">
            <span className="k">Passed / Failed / Error</span>
            <span className="v">
              <span style={{ color: 'var(--passed)' }}>{as2?.passed ?? 0}</span> /{' '}
              <span style={{ color: 'var(--failed)' }}>{as2?.failed ?? 0}</span> /{' '}
              <span style={{ color: 'var(--error)' }}>{as2?.error ?? 0}</span>
            </span>
          </div>
        </div>

        <div className="kv-card">
          <h4>ActionScript 3 (AVM2)</h4>
          <div className="kv-row">
            <span className="k">Total Tests</span>
            <span className="v">{as3?.total ?? 0}</span>
          </div>
          <div className="kv-row">
            <span className="k">Passed / Failed / Error</span>
            <span className="v">
              <span style={{ color: 'var(--passed)' }}>{as3?.passed ?? 0}</span> /{' '}
              <span style={{ color: 'var(--failed)' }}>{as3?.failed ?? 0}</span> /{' '}
              <span style={{ color: 'var(--error)' }}>{as3?.error ?? 0}</span>
            </span>
          </div>
        </div>
      </div>

      <div>
        <div
          style={{
            fontSize: 12,
            fontWeight: 600,
            color: 'var(--text-secondary)',
            marginBottom: 10,
            textTransform: 'uppercase',
            letterSpacing: '0.04em',
          }}
        >
          Tags ({tags.length})
        </div>
        {tags.length === 0 ? (
          <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>No tags yet.</div>
        ) : (
          <div className="category-cards">
            {tags.map((tg) => {
              const pct =
                tg.counts.total > 0 ? Math.round((tg.counts.passed / tg.counts.total) * 100) : 0;
              return (
                <div
                  key={tg.name}
                  className="category-card"
                  onClick={() => onSelectTag(tg.name)}
                  title={`Filter to #${tg.name}`}
                >
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: 7, minWidth: 0 }}>
                      <Tag size={15} style={{ color: 'var(--accent)', flexShrink: 0 }} />
                      <strong
                        className="mono"
                        style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}
                      >
                        #{tg.name}
                      </strong>
                    </div>
                    <span className="mono" style={{ fontSize: 12, fontWeight: 700 }}>
                      {pct}%
                    </span>
                  </div>
                  <div className="pass-rate-track" style={{ marginTop: 10, height: 6 }}>
                    <div
                      className="pass-rate-seg passed"
                      style={{ width: tg.counts.total ? `${(tg.counts.passed / tg.counts.total) * 100}%` : '0%' }}
                    />
                    <div
                      className="pass-rate-seg failed"
                      style={{ width: tg.counts.total ? `${(tg.counts.failed / tg.counts.total) * 100}%` : '0%' }}
                    />
                    <div
                      className="pass-rate-seg error"
                      style={{ width: tg.counts.total ? `${(tg.counts.error / tg.counts.total) * 100}%` : '0%' }}
                    />
                  </div>
                  <div className="mini-counts" style={{ marginTop: 8 }}>
                    <span className="mini-badge passed">{tg.counts.passed} pass</span>
                    {tg.counts.failed > 0 && <span className="mini-badge failed">{tg.counts.failed} fail</span>}
                    {tg.counts.error > 0 && <span className="mini-badge error">{tg.counts.error} err</span>}
                    {tg.counts.untested > 0 && <span className="mini-badge untested">{tg.counts.untested} unt</span>}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
};

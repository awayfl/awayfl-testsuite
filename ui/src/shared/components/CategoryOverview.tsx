import React from 'react';
import { FolderOpen, Layers } from 'lucide-react';
import { Manifest, formatCategoryLabel } from '../types';

interface CategoryOverviewProps {
  manifest: Manifest;
  onSelectCategory: (catPath: string) => void;
  onSelectStatus?: (status: 'failed' | 'error') => void;
}

export const CategoryOverview: React.FC<CategoryOverviewProps> = ({
  manifest,
  onSelectCategory,
}) => {
  const as2 = manifest.summary.byAsVersion?.['2'];
  const as3 = manifest.summary.byAsVersion?.['3'];

  return (
    <div className="inspector-inner">
      <div className="inspector-header">
        <div className="inspector-title-group">
          <div className="breadcrumb">
            <Layers size={13} /> Suite Overview
          </div>
          <h2>Functional Category Breakdown</h2>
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
          Categories ({manifest.categories.length})
        </div>
        <div className="category-cards">
          {manifest.categories.map((cat) => {
            const pct =
              cat.counts.total > 0 ? Math.round((cat.counts.passed / cat.counts.total) * 100) : 0;
            return (
              <div
                key={cat.path}
                className="category-card"
                onClick={() => onSelectCategory(cat.path)}
                title={`Filter to ${cat.path}`}
              >
                <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                  <div style={{ display: 'flex', alignItems: 'center', gap: 7, minWidth: 0 }}>
                    <FolderOpen size={15} style={{ color: 'var(--accent)', flexShrink: 0 }} />
                    <strong
                      style={{
                        overflow: 'hidden',
                        textOverflow: 'ellipsis',
                        whiteSpace: 'nowrap',
                      }}
                    >
                      {formatCategoryLabel(cat.path)}
                    </strong>
                  </div>
                  <span className="mono" style={{ fontSize: 12, fontWeight: 700 }}>
                    {pct}%
                  </span>
                </div>
                <div className="mono" style={{ fontSize: 11, color: 'var(--text-muted)', marginTop: 3 }}>
                  {cat.path}
                </div>
                <div className="pass-rate-track" style={{ marginTop: 10, height: 6 }}>
                  <div
                    className="pass-rate-seg passed"
                    style={{
                      width: cat.counts.total ? `${(cat.counts.passed / cat.counts.total) * 100}%` : '0%',
                    }}
                  />
                  <div
                    className="pass-rate-seg failed"
                    style={{
                      width: cat.counts.total ? `${(cat.counts.failed / cat.counts.total) * 100}%` : '0%',
                    }}
                  />
                  <div
                    className="pass-rate-seg error"
                    style={{
                      width: cat.counts.total ? `${(cat.counts.error / cat.counts.total) * 100}%` : '0%',
                    }}
                  />
                </div>
                <div className="mini-counts" style={{ marginTop: 8 }}>
                  <span className="mini-badge passed">{cat.counts.passed} pass</span>
                  {cat.counts.failed > 0 && (
                    <span className="mini-badge failed">{cat.counts.failed} fail</span>
                  )}
                  {cat.counts.error > 0 && (
                    <span className="mini-badge error">{cat.counts.error} err</span>
                  )}
                  {cat.counts.untested > 0 && (
                    <span className="mini-badge untested">{cat.counts.untested} unt</span>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};

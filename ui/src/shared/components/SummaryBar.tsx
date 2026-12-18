import React from 'react';
import { Counts, Status } from '../types';

interface SummaryBarProps {
  counts: Counts;
  swfCount: number;
  activeStatus: Status | 'all';
  onSelectStatus: (status: Status | 'all') => void;
}

export const SummaryBar: React.FC<SummaryBarProps> = ({
  counts,
  swfCount,
  activeStatus,
  onSelectStatus,
}) => {
  const tested = counts.passed + counts.failed + counts.error;
  const passRate = counts.total > 0 ? Math.round((counts.passed / counts.total) * 1000) / 10 : 0;
  const pct = (n: number) => (counts.total > 0 ? `${(n / counts.total) * 100}%` : '0%');

  const toggle = (status: Status | 'all') => {
    onSelectStatus(activeStatus === status && status !== 'all' ? 'all' : status);
  };

  return (
    <div className="summary-bar">
      <div className="stat-pills">
        <button
          type="button"
          className={`stat-pill ${activeStatus === 'all' ? 'active' : ''}`}
          onClick={() => toggle('all')}
        >
          <span>All Tests</span>
          <span className="count">{counts.total.toLocaleString()}</span>
        </button>

        <button
          type="button"
          className={`stat-pill passed ${activeStatus === 'passed' ? 'active' : ''}`}
          onClick={() => toggle('passed')}
        >
          <span className="dot" />
          <span>Passed</span>
          <span className="count">{counts.passed.toLocaleString()}</span>
        </button>

        <button
          type="button"
          className={`stat-pill failed ${activeStatus === 'failed' ? 'active' : ''}`}
          onClick={() => toggle('failed')}
        >
          <span className="dot" />
          <span>Failed</span>
          <span className="count">{counts.failed.toLocaleString()}</span>
        </button>

        <button
          type="button"
          className={`stat-pill error ${activeStatus === 'error' ? 'active' : ''}`}
          onClick={() => toggle('error')}
        >
          <span className="dot" />
          <span>Error</span>
          <span className="count">{counts.error.toLocaleString()}</span>
        </button>

        <button
          type="button"
          className={`stat-pill untested ${activeStatus === 'untested' ? 'active' : ''}`}
          onClick={() => toggle('untested')}
        >
          <span className="dot" />
          <span>Untested</span>
          <span className="count">{counts.untested.toLocaleString()}</span>
        </button>

        <span style={{ fontSize: 12, color: 'var(--text-muted)', marginLeft: 4 }}>
          {swfCount.toLocaleString()} SWF{swfCount === 1 ? '' : 's'}
        </span>
      </div>

      <div className="pass-rate-box" title={`${counts.passed} passed / ${counts.total} total (${tested} executed)`}>
        <div className="pass-rate-track">
          <div className="pass-rate-seg passed" style={{ width: pct(counts.passed) }} />
          <div className="pass-rate-seg failed" style={{ width: pct(counts.failed) }} />
          <div className="pass-rate-seg error" style={{ width: pct(counts.error) }} />
          <div className="pass-rate-seg untested" style={{ width: pct(counts.untested) }} />
        </div>
        <span className="pass-rate-label">{passRate.toFixed(1)}%</span>
      </div>
    </div>
  );
};

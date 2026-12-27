import React from 'react';
import { History } from 'lucide-react';
import { HistoryEntry } from '../types';
import { StatusBadge } from './StatusBadge';

interface HistoryViewProps {
  history: HistoryEntry[] | null;
  loading: boolean;
  error: string | null;
  repoUrl?: string;
}

const REPO_URL = 'https://github.com/awayfl/awayfl-testsuite';

function formatDate(iso: string): string {
  const t = new Date(iso);
  return Number.isNaN(t.getTime()) ? iso : t.toLocaleString();
}

function resultStatus(result: HistoryEntry['result']) {
  return result === 'success' ? 'passed' : result === 'failed' ? 'failed' : 'untested';
}

export const HistoryView: React.FC<HistoryViewProps> = ({ history, loading, error, repoUrl = REPO_URL }) => {
  if (loading && !history) {
    return (
      <div className="card">
        <div className="card-body" style={{ color: 'var(--text-muted)', padding: 32, textAlign: 'center' }}>
          Loading history…
        </div>
      </div>
    );
  }
  if (error) {
    return (
      <div className="alert-banner error">
        <div>Failed to load history: {error}</div>
      </div>
    );
  }
  const entries = history ?? [];
  return (
    <div className="card">
      <div className="card-header" style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
        <History size={14} /> Run History ({entries.length})
      </div>
      {entries.length === 0 ? (
        <div className="card-body" style={{ color: 'var(--text-muted)', padding: 32, textAlign: 'center' }}>
          No committed history for this test yet.
        </div>
      ) : (
        <table className="data-table history-table">
          <thead>
            <tr>
              <th>Result</th>
              <th>Version</th>
              <th>Commit</th>
              <th>Date</th>
              <th>Baseline</th>
              <th>Change</th>
              <th>Details</th>
            </tr>
          </thead>
          <tbody>
            {entries.map((h, i) => (
              <tr key={`${h.commit}-${h.baseline}-${i}`}>
                <td>
                  <StatusBadge status={resultStatus(h.result)} label={h.result} />
                </td>
                <td className="mono">
                  {h.version ?? '—'}
                  {h.awayflVersion && (
                    <span className="history-awayfl" title="awayfl-player version">
                      {' '}AFL {h.awayflVersion}
                    </span>
                  )}
                </td>
                <td>
                  <a
                    className="mono history-commit"
                    href={`${repoUrl}/commit/${h.commit}`}
                    target="_blank"
                    rel="noreferrer"
                    title="Open commit on GitHub"
                  >
                    {h.commit}
                  </a>
                </td>
                <td style={{ whiteSpace: 'nowrap' }}>{formatDate(h.date)}</td>
                <td>
                  <span className={`mini-badge ${h.baseline.startsWith('FP') ? 'baseline-fp' : 'baseline-afl'}`}>
                    {h.baseline}
                  </span>
                </td>
                <td>{h.commitMessage}</td>
                <td className="mono history-error">{h.error ?? ''}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  );
};

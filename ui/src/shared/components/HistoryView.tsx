import React, { useMemo } from 'react';
import { History, TrendingDown, TrendingUp, Clock } from 'lucide-react';
import { HistoryEntry, Status } from '../types';
import { StatusBadge } from './StatusBadge';

interface HistoryViewProps {
  history: HistoryEntry[] | null;
  loading: boolean;
  error: string | null;
  repoUrl?: string;
}

const REPO_URL = 'https://github.com/awayfl/awayfl-testsuite';
const STRIP_LIMIT = 30;

/** Backend results are 'success' | 'failed' | 'unknown'; map them onto UI statuses. */
export function historyStatus(result: string | null | undefined): Status {
  switch (result) {
    case 'success':
    case 'passed':
      return 'passed';
    case 'failed':
      return 'failed';
    case 'error':
      return 'error';
    default:
      return 'untested';
  }
}

const isBad = (s: Status) => s === 'failed' || s === 'error';

function formatDate(iso: string): string {
  const t = new Date(iso);
  if (Number.isNaN(t.getTime())) return iso;
  return t.toLocaleString(undefined, {
    year: 'numeric',
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });
}

function versionLabel(h: HistoryEntry): string {
  return h.version ? h.version : h.commit;
}

type Change = 'regression' | 'fixed' | null;

interface Row {
  entry: HistoryEntry;
  status: Status;
  /** Chronologically previous run of the same baseline (entries are newest first). */
  prev: HistoryEntry | null;
  change: Change;
}

/**
 * Compare each run with the previous run of the same baseline, so an older
 * AwayFL_n recording sitting between FP_n runs is not read as a flip.
 */
function buildRows(entries: HistoryEntry[]): Row[] {
  return entries.map((entry, i) => {
    const status = historyStatus(entry.result);
    let prev: HistoryEntry | null = null;
    for (let j = i + 1; j < entries.length; j++) {
      if (entries[j].baseline === entry.baseline) {
        prev = entries[j];
        break;
      }
    }
    let change: Change = null;
    if (prev) {
      const ps = historyStatus(prev.result);
      if (ps === 'passed' && isBad(status)) change = 'regression';
      else if (isBad(ps) && status === 'passed') change = 'fixed';
    }
    return { entry, status, prev, change };
  });
}

function tooltip(h: HistoryEntry): string {
  const parts = [
    versionLabel(h) + (h.version ? ' (' + h.commit + ')' : ''),
    formatDate(h.date),
    h.baseline,
    historyStatus(h.result),
  ];
  if (h.error) parts.push(h.error);
  return parts.join(' · ');
}

const ChangePill: React.FC<{ change: Change }> = ({ change }) => {
  if (!change) return null;
  return (
    <span
      className={`history-change ${change}`}
      title={
        change === 'regression'
          ? 'The previous run of this baseline passed; this run failed'
          : 'The previous run of this baseline failed; this run passed'
      }
    >
      {change === 'regression' ? <TrendingDown size={11} /> : <TrendingUp size={11} />}
      {change === 'regression' ? 'Regression' : 'Fixed'}
    </span>
  );
};

export const HistoryView: React.FC<HistoryViewProps> = ({ history, loading, error, repoUrl = REPO_URL }) => {
  const entries = history ?? [];
  const rows = useMemo(() => buildRows(entries), [entries]);

  if (error && !history) {
    return (
      <div className="alert-banner error" role="alert">
        <div>Failed to load history: {error}</div>
      </div>
    );
  }
  if (!history) {
    return (
      <div className="card">
        <div className="card-body history-state" aria-busy={loading || undefined}>
          {loading ? 'Loading history…' : 'No history loaded.'}
        </div>
      </div>
    );
  }

  if (entries.length === 0) {
    return (
      <div className="card">
        <div className="card-header history-card-title">
          <History size={14} /> Run History
        </div>
        <div className="card-body history-state">
          No committed history for this test yet. History appears once a run result has been committed.
        </div>
      </div>
    );
  }

  const total = rows.length;
  const passed = rows.filter((r) => r.status === 'passed').length;
  const failed = rows.filter((r) => r.status === 'failed').length;
  const errored = rows.filter((r) => r.status === 'error').length;
  const passRate = Math.round((passed / total) * 100);

  const latest = rows[0];
  // Most recent earlier passing run of the same baseline as the latest run.
  let lastPass: HistoryEntry | null = null;
  if (latest.status !== 'passed') {
    for (let j = 1; j < entries.length; j++) {
      if (entries[j].baseline === latest.entry.baseline && historyStatus(entries[j].result) === 'passed') {
        lastPass = entries[j];
        break;
      }
    }
  }

  // Oldest on the left, newest on the right.
  const strip = rows.slice(0, STRIP_LIMIT).reverse();

  let callout: React.ReactNode = null;
  if (latest.change === 'regression') {
    callout = (
      <div className="history-callout regression">
        <TrendingDown size={14} />
        <span>
          <strong>Regression:</strong> the latest run ({versionLabel(latest.entry)}) failed after passing at{' '}
          {latest.prev ? versionLabel(latest.prev) : 'the previous run'}.
        </span>
      </div>
    );
  } else if (latest.change === 'fixed') {
    callout = (
      <div className="history-callout fixed">
        <TrendingUp size={14} />
        <span>
          <strong>Fixed:</strong> the latest run ({versionLabel(latest.entry)}) passed after failing at{' '}
          {latest.prev ? versionLabel(latest.prev) : 'the previous run'}.
        </span>
      </div>
    );
  } else if (lastPass) {
    callout = (
      <div className="history-callout failing">
        <Clock size={14} />
        <span>
          Currently {latest.status === 'error' ? 'erroring' : 'failing'}. Last passed at{' '}
          <strong>{versionLabel(lastPass)}</strong>
          {lastPass.version ? <span className="mono"> ({lastPass.commit})</span> : null}{' '}
          <span title={lastPass.date}>({formatDate(lastPass.date)})</span>
        </span>
      </div>
    );
  } else if (isBad(latest.status) && rows.length > 1) {
    callout = (
      <div className="history-callout failing">
        <Clock size={14} />
        <span>Currently {latest.status === 'error' ? 'erroring' : 'failing'}, with no passing run in the recorded history.</span>
      </div>
    );
  }

  return (
    <div className="history-view">
      <div className="card history-summary">
        <div className="history-summary-stats">
          <div className="history-stat">
            <span className="history-stat-value">{total}</span>
            <span className="history-stat-label">{total === 1 ? 'run' : 'runs'}</span>
          </div>
          <div className="history-stat passed">
            <span className="history-stat-value">{passed}</span>
            <span className="history-stat-label">passed</span>
          </div>
          <div className="history-stat failed">
            <span className="history-stat-value">{failed}</span>
            <span className="history-stat-label">failed</span>
          </div>
          {errored > 0 && (
            <div className="history-stat error">
              <span className="history-stat-value">{errored}</span>
              <span className="history-stat-label">error</span>
            </div>
          )}
          <div className="history-stat">
            <span className="history-stat-value">{passRate}%</span>
            <span className="history-stat-label">pass rate</span>
          </div>
          <div className="history-strip" role="img" aria-label={`Recent runs, oldest to newest: ${strip.map((r) => r.status).join(', ')}`}>
            <span className="history-strip-caption">older</span>
            {strip.map((r, i) => (
              <span
                key={`${r.entry.commit}-${r.entry.baseline}-${i}`}
                className={`history-strip-bar ${r.status}${r.change ? ' ' + r.change : ''}`}
                title={tooltip(r.entry) + (r.change ? ' · ' + (r.change === 'regression' ? 'Regression' : 'Fixed') : '')}
              />
            ))}
            <span className="history-strip-caption">newer</span>
          </div>
        </div>
        {callout}
      </div>

      <div className="card">
        <div className="card-header history-card-title">
          <History size={14} /> Run History ({total})
          <span className="history-card-note">newest first</span>
        </div>
        <div className="history-table-wrap">
          <table className="data-table history-table">
            <thead>
              <tr>
                <th>Version / Commit</th>
                <th>Date</th>
                <th>Baseline</th>
                <th>Result</th>
                <th>Details</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r, i) => {
                const h = r.entry;
                return (
                  <tr key={`${h.commit}-${h.baseline}-${i}`}>
                    <td>
                      <div className="history-version">
                        {h.version && (
                          <span className="history-version-pill" title="Testsuite release that contains this commit">
                            {h.version}
                          </span>
                        )}
                        <a
                          className="mono history-commit"
                          href={`${repoUrl}/commit/${h.commit}`}
                          target="_blank"
                          rel="noreferrer"
                          title={`${h.commit}${h.commitMessage ? ' — ' + h.commitMessage : ''}`}
                        >
                          {h.commit}
                        </a>
                        {h.awayflVersion && (
                          <span className="history-awayfl" title="awayfl-player version in yarn.lock at this commit">
                            AFL {h.awayflVersion}
                          </span>
                        )}
                      </div>
                    </td>
                    <td className="history-date" title={h.date}>
                      {formatDate(h.date)}
                    </td>
                    <td>
                      <span className={`mini-badge mono ${h.baseline?.startsWith('FP') ? 'baseline-fp' : 'baseline-afl'}`}>
                        {h.baseline}
                      </span>
                    </td>
                    <td>
                      <div className="history-result">
                        <StatusBadge status={r.status} />
                        <ChangePill change={r.change} />
                      </div>
                    </td>
                    <td className="history-details">
                      {h.error && <div className="mono history-error">{h.error}</div>}
                      {h.commitMessage && <div className="history-message">{h.commitMessage}</div>}
                      {!h.error && !h.commitMessage && <span className="history-message">—</span>}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};

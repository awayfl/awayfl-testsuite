import React, { useEffect, useState } from 'react';
import { Settings, X, AlertTriangle } from 'lucide-react';
import { fetchLocalConfig, saveLocalConfig } from './serverAdapter';

interface LocalConfigModalProps {
  apiBase: string;
  onClose: () => void;
  onSaved: () => void;
}

/** Edits machine-specific paths stored in the gitignored viewer.config.local.json. */
export const LocalConfigModal: React.FC<LocalConfigModalProps> = ({ apiBase, onClose, onSaved }) => {
  const [debuggerPath, setDebuggerPath] = useState('');
  const [logsPath, setLogsPath] = useState('');
  const [debuggerEffective, setDebuggerEffective] = useState('');
  const [logsEffective, setLogsEffective] = useState('');
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    fetchLocalConfig(apiBase)
      .then((cfg) => {
        setDebuggerPath(cfg.pathToFPDebugger);
        setLogsPath(cfg.pathToFPLogs);
        setDebuggerEffective(cfg.pathToFPDebuggerEffective);
        setLogsEffective(cfg.pathToFPLogsEffective);
      })
      .catch((err) => setError(err instanceof Error ? err.message : String(err)));
  }, [apiBase]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      await saveLocalConfig(apiBase, { pathToFPDebugger: debuggerPath, pathToFPLogs: logsPath });
      onSaved();
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err));
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-box" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <h3 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <Settings size={16} style={{ color: 'var(--accent)' }} /> Local Settings
          </h3>
          <button type="button" className="btn btn-ghost btn-sm" onClick={onClose}>
            <X size={16} />
          </button>
        </div>
        <form onSubmit={handleSubmit} className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          {error && (
            <div className="alert-banner error">
              <AlertTriangle size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              <span>{error}</span>
            </div>
          )}
          <div className="form-field">
            <label htmlFor="local-fp-debugger">Flash Player debugger path</label>
            <input
              id="local-fp-debugger"
              type="text"
              className="text-input mono"
              value={debuggerPath}
              onChange={(e) => setDebuggerPath(e.target.value)}
            />
            {debuggerEffective && <span className="mono" style={{ fontSize: 11 }}>In use: {debuggerEffective}</span>}
          </div>
          <div className="form-field">
            <label htmlFor="local-fp-logs">Flash Player log path</label>
            <input
              id="local-fp-logs"
              type="text"
              className="text-input mono"
              value={logsPath}
              onChange={(e) => setLogsPath(e.target.value)}
            />
            {logsEffective && <span className="mono" style={{ fontSize: 11 }}>In use: {logsEffective}</span>}
          </div>
          <p style={{ margin: 0, fontSize: 12 }}>Saved in viewer.config.local.json, which git ignores. Leave a field empty to use the default.</p>
          <div className="modal-footer" style={{ margin: '6px -18px -18px' }}>
            <button type="button" className="btn" onClick={onClose}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving}>
              {saving ? 'Saving…' : 'Save'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

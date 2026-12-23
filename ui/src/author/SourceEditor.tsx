import React, { useCallback, useEffect, useState } from 'react';
import { Save, Hammer, RefreshCw, AlertTriangle, CheckCircle2 } from 'lucide-react';
import { buildTestOnServer, fetchSourceOnServer, saveSourceOnServer, SourceFileInfo } from './serverAdapter';

interface SourceEditorProps {
  apiBase: string;
  swfId: string;
  /** Compiler output to show initially (e.g. from a failed create). */
  initialOutput?: string | null;
  initialOutputFailed?: boolean;
  /** Called after a successful build so the list can refresh. */
  onBuilt?: () => void;
}

interface OutputState {
  kind: 'success' | 'error' | 'info';
  text: string;
  output?: string;
}

/** Plain AS3 source editor with Save and Build (GET /source, POST /saveSource, POST /buildTest). */
export const SourceEditor: React.FC<SourceEditorProps> = ({
  apiBase,
  swfId,
  initialOutput,
  initialOutputFailed,
  onBuilt,
}) => {
  const [files, setFiles] = useState<SourceFileInfo[]>([]);
  const [file, setFile] = useState<string>('');
  const [content, setContent] = useState('');
  const [savedContent, setSavedContent] = useState('');
  const [hasBuildScript, setHasBuildScript] = useState(false);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [noSource, setNoSource] = useState(false);
  const [busy, setBusy] = useState<'save' | 'build' | null>(null);
  const [feedback, setFeedback] = useState<OutputState | null>(
    initialOutput
      ? { kind: initialOutputFailed ? 'error' : 'info', text: initialOutputFailed ? 'Build failed' : 'Compiler output', output: initialOutput }
      : null
  );

  const dirty = content !== savedContent;

  const load = useCallback(
    async (targetFile?: string) => {
      setLoading(true);
      setLoadError(null);
      setNoSource(false);
      try {
        const res = await fetchSourceOnServer(apiBase, swfId, targetFile);
        if (res.ok && res.data) {
          setFiles(res.data.files);
          setFile(res.data.file);
          setContent(res.data.content);
          setSavedContent(res.data.content);
          setHasBuildScript(res.data.hasBuildScript);
        } else {
          setNoSource(Boolean(res.notFound));
          setLoadError(res.error || 'Failed to load source');
        }
      } catch (err) {
        setLoadError(err instanceof Error ? err.message : String(err));
      } finally {
        setLoading(false);
      }
    },
    [apiBase, swfId]
  );

  useEffect(() => {
    setFeedback(
      initialOutput
        ? { kind: initialOutputFailed ? 'error' : 'info', text: initialOutputFailed ? 'Build failed' : 'Compiler output', output: initialOutput }
        : null
    );
    load();
    // initialOutput is only read when the selected test changes
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [load]);

  const switchFile = async (next: string) => {
    if (next === file) return;
    if (dirty && !window.confirm('Discard unsaved changes to ' + file + '?')) return;
    await load(next);
  };

  const save = async (): Promise<boolean> => {
    const res = await saveSourceOnServer(apiBase, { swf: swfId, file, content });
    if (res.ok) {
      setSavedContent(content);
      return true;
    }
    setFeedback({ kind: 'error', text: res.error || 'Failed to save source' });
    return false;
  };

  const handleSave = async () => {
    setBusy('save');
    setFeedback(null);
    try {
      if (await save()) {
        setFeedback({ kind: 'success', text: `Saved ${files.find((f) => f.name === file)?.path ?? `test_sources/${swfId}/${file}`}` });
      }
    } catch (err) {
      setFeedback({ kind: 'error', text: err instanceof Error ? err.message : String(err) });
    } finally {
      setBusy(null);
    }
  };

  const handleBuild = async () => {
    setBusy('build');
    setFeedback(null);
    try {
      if (dirty && !(await save())) return;
      const res = await buildTestOnServer(apiBase, swfId);
      if (res.ok && res.data) {
        setFeedback({ kind: 'success', text: `Build succeeded: ${res.data.swfPath}`, output: res.data.output });
        onBuilt?.();
      } else {
        setFeedback({ kind: 'error', text: res.error || 'Build failed', output: res.output });
      }
    } catch (err) {
      setFeedback({ kind: 'error', text: err instanceof Error ? err.message : String(err) });
    } finally {
      setBusy(null);
    }
  };

  const onKeyDown = (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 's') {
      e.preventDefault();
      if (dirty && !busy) handleSave();
      return;
    }
    if (e.key === 'Tab') {
      e.preventDefault();
      const el = e.currentTarget;
      const start = el.selectionStart;
      const end = el.selectionEnd;
      const next = content.slice(0, start) + '\t' + content.slice(end);
      setContent(next);
      window.requestAnimationFrame(() => {
        el.selectionStart = el.selectionEnd = start + 1;
      });
    }
  };

  return (
    <div className="card">
      <div className="card-header" style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
        <span>Source</span>
        {files.length > 1 ? (
          <select
            className="filter-select mono"
            value={file}
            onChange={(e) => switchFile(e.target.value)}
            aria-label="Source file"
          >
            {files.map((f) => (
              <option key={f.name} value={f.name}>
                {f.name}
              </option>
            ))}
          </select>
        ) : (
          file && <span className="mono" style={{ fontWeight: 400, color: 'var(--text-muted)' }}>{files.find((f) => f.name === file)?.path ?? `test_sources/${swfId}/${file}`}</span>
        )}
        {dirty && <span className="mini-badge untested">unsaved</span>}
        <span style={{ flex: 1 }} />
        <button type="button" className="btn btn-sm" onClick={() => load(file)} disabled={loading || busy !== null} title="Reload source from disk">
          <RefreshCw size={13} className={loading ? 'spin' : ''} /> Reload
        </button>
        <button type="button" className="btn btn-sm" onClick={handleSave} disabled={!dirty || busy !== null || loading || Boolean(loadError)}>
          <Save size={13} /> {busy === 'save' ? 'Saving…' : 'Save'}
        </button>
        <button
          type="button"
          className="btn btn-primary btn-sm"
          onClick={handleBuild}
          disabled={busy !== null || loading || Boolean(loadError) || !hasBuildScript}
          title={hasBuildScript ? 'Save if needed, then run build.sh (mxmlc)' : 'No build.sh for this test'}
        >
          <Hammer size={13} /> {busy === 'build' ? 'Building…' : 'Build'}
        </button>
      </div>

      <div className="card-body" style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
        {loadError && (
          <div className={`alert-banner ${noSource ? '' : 'error'}`}>
            <AlertTriangle size={15} style={{ flexShrink: 0, marginTop: 1 }} />
            <span>
              {loadError}
              {noSource && ' — this test has no editable AS3 source (for example an uploaded SWF).'}
            </span>
          </div>
        )}

        {!loadError && (
          <textarea
            className="source-editor mono"
            value={content}
            onChange={(e) => setContent(e.target.value)}
            onKeyDown={onKeyDown}
            spellCheck={false}
            wrap="off"
            disabled={loading}
            aria-label={`AS3 source of ${swfId}`}
          />
        )}

        {feedback && (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            <div className={`alert-banner ${feedback.kind === 'success' ? 'success' : feedback.kind === 'error' ? 'error' : ''}`}>
              {feedback.kind === 'success' ? (
                <CheckCircle2 size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              ) : (
                <AlertTriangle size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              )}
              <span>{feedback.text}</span>
            </div>
            {feedback.output && (
              <>
                <label style={{ fontSize: 11, color: 'var(--text-muted)' }}>Compiler output</label>
                <pre className="compiler-output mono">{feedback.output}</pre>
              </>
            )}
          </div>
        )}
      </div>
    </div>
  );
};

import React, { useState } from 'react';
import { FilePlus2, X, AlertTriangle, CheckCircle2 } from 'lucide-react';
import { RECOMMENDED_TAGS } from '../shared/types';
import { createTestOnServer } from './serverAdapter';
import { TagPicker } from './TagPicker';

interface CreateTestModalProps {
  apiBase: string;
  existingNames: string[];
  onClose: () => void;
  /** Called when the test exists on disk (even if its build failed), with any compiler output. */
  onCreated: (swfId: string, compilerOutput: string | null, buildFailed: boolean) => void;
}

const AS3_NAME = /^[A-Za-z_][A-Za-z0-9_]*$/;

/** Creates a new AS3 test from the GridTestBase template (POST /createTest) and builds it with mxmlc. */
export const CreateTestModal: React.FC<CreateTestModalProps> = ({
  apiBase,
  existingNames,
  onClose,
  onCreated,
}) => {
  const [name, setName] = useState('');
  const [tags, setTags] = useState<string[]>([]);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [compilerOutput, setCompilerOutput] = useState<string | null>(null);
  const [failedSwf, setFailedSwf] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setCompilerOutput(null);
    setFailedSwf(null);

    const cleanName = name.trim();
    if (!AS3_NAME.test(cleanName)) {
      setError('Name must be a valid AS3 identifier: letters, digits and underscores, not starting with a digit.');
      return;
    }
    if (tags.length === 0) {
      setError('Add at least one tag.');
      return;
    }
    if (existingNames.includes(cleanName)) {
      setError(`A test named ${cleanName} already exists.`);
      return;
    }

    setSubmitting(true);
    try {
      const res = await createTestOnServer(apiBase, { name: cleanName, tags, force: false });
      if (res.ok && res.data) {
        onCreated(res.data.swf, res.data.compilerOutput ?? null, false);
      } else {
        setError(res.error || 'Failed to create test.');
        if (res.compilerOutput) setCompilerOutput(res.compilerOutput);
        if (res.swf) setFailedSwf(res.swf);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-box" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <h3 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <FilePlus2 size={16} style={{ color: 'var(--accent)' }} /> New AS3 Test
          </h3>
          <button type="button" className="btn btn-ghost btn-sm" onClick={onClose}>
            <X size={16} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="modal-body" style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          <div style={{ fontSize: 12, color: 'var(--text-muted)' }}>
            Scaffolds <code className="mono">test_sources/&lt;name&gt;/&lt;name&gt;.as</code> from{' '}
            <code className="mono">framework.GridTestBase</code> and compiles it with mxmlc. To add an
            already compiled SWF, use Upload SWF instead.
          </div>

          {error && (
            <div className="alert-banner error">
              <AlertTriangle size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              <span>{error}</span>
            </div>
          )}

          {compilerOutput && (
            <div className="form-field">
              <label>Compiler output</label>
              <pre className="compiler-output mono">{compilerOutput}</pre>
            </div>
          )}

          {failedSwf && (
            <div className="alert-banner">
              <CheckCircle2 size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              <span>
                The source for <code className="mono">{failedSwf}</code> was created. Open it in the Source
                tab to fix the errors and build again.
              </span>
              <button
                type="button"
                className="btn btn-sm"
                onClick={() => onCreated(failedSwf, compilerOutput, true)}
              >
                Open source
              </button>
            </div>
          )}

          <div className="form-field">
            <label htmlFor="create-test-name">Test Name</label>
            <input
              id="create-test-name"
              type="text"
              className="text-input mono"
              placeholder="e.g. MyNewTest"
              value={name}
              onChange={(e) => setName(e.target.value)}
              autoFocus
            />
          </div>

          <TagPicker tags={tags} onChange={setTags} label="Tags (at least one)" suggestions={RECOMMENDED_TAGS} />

          <div className="modal-footer" style={{ margin: '6px -18px -18px' }}>
            <button type="button" className="btn" onClick={onClose}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={submitting}>
              <FilePlus2 size={13} /> {submitting ? 'Creating & building…' : 'Create & Build'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

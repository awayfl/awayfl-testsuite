import React, { useState } from 'react';
import { Upload, X, Plus, AlertTriangle, CheckCircle2, FileCode2 } from 'lucide-react';
import {
  RECOMMENDED_CATEGORIES,
  RECOMMENDED_TAGS,
  normalizeTagSlug,
} from '../shared/types';
import { addSwfOnServer } from './serverAdapter';

interface AddSwfModalProps {
  apiBase: string;
  existingCategories: string[];
  onClose: () => void;
  onAdded: (swfId: string) => void;
}

function arrayBufferToBase64(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let binary = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

export const AddSwfModal: React.FC<AddSwfModalProps> = ({
  apiBase,
  existingCategories,
  onClose,
  onAdded,
}) => {
  const [file, setFile] = useState<File | null>(null);
  const [swfName, setSwfName] = useState('');
  const [category, setCategory] = useState('shapes');
  const [tags, setTags] = useState<string[]>([]);
  const [tagDraft, setTagDraft] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  const handleFilePick = (picked: File | null) => {
    setFile(picked);
    setError(null);
    if (picked) {
      const base = picked.name.replace(/\.swf$/i, '').replace(/[^a-zA-Z0-9_\-]/g, '_');
      if (!swfName) setSwfName(base);
    }
  };

  const addTag = (raw: string) => {
    const slug = normalizeTagSlug(raw);
    if (!slug) return;
    if (!tags.includes(slug)) setTags((prev) => [...prev, slug]);
    setTagDraft('');
  };

  const removeTag = (slug: string) => {
    setTags((prev) => prev.filter((t) => t !== slug));
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);

    if (!file) {
      setError('Please select a .swf file to upload.');
      return;
    }

    const cleanCat = category
      .trim()
      .replace(/^\/+|\/+$/g, '')
      .replace(/\\/g, '/');
    const cleanName = swfName.trim().replace(/\.swf$/i, '');

    if (!cleanCat || !cleanName) {
      setError('Both category path and SWF name are required.');
      return;
    }

    setSubmitting(true);
    try {
      const buf = await file.arrayBuffer();
      const dataBase64 = arrayBufferToBase64(buf);
      const res = await addSwfOnServer(apiBase, {
        category: cleanCat,
        name: cleanName,
        dataBase64,
        ...(tags.length > 0 ? { tags } : {}),
      });

      if (res.ok && res.data) {
        setSuccess(`Added ${res.data.path}`);
        onAdded(res.data.swf);
      } else {
        setError(res.error || 'Failed to upload SWF.');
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
            <Upload size={16} style={{ color: 'var(--accent)' }} /> Add New SWF Test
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

          {success && (
            <div className="alert-banner success">
              <CheckCircle2 size={15} style={{ flexShrink: 0, marginTop: 1 }} />
              <span>{success}</span>
            </div>
          )}

          <div className="form-field">
            <label>SWF File (.swf)</label>
            <label
              style={{
                border: '1px dashed var(--border-strong)',
                borderRadius: 'var(--radius-md)',
                padding: '16px',
                textAlign: 'center',
                cursor: 'pointer',
                background: 'var(--bg-surface-2)',
                display: 'flex',
                flexDirection: 'column',
                alignItems: 'center',
                gap: 6,
              }}
            >
              <FileCode2 size={20} style={{ color: 'var(--accent)' }} />
              <span style={{ fontWeight: 500 }}>
                {file ? `${file.name} (${(file.size / 1024).toFixed(1)} KB)` : 'Click to choose a .swf file'}
              </span>
              <input
                type="file"
                accept=".swf"
                style={{ display: 'none' }}
                onChange={(e) => handleFilePick(e.target.files?.[0] ?? null)}
              />
            </label>
          </div>

          <div className="form-field">
            <label htmlFor="add-swf-name">Test Name (without .swf extension)</label>
            <input
              id="add-swf-name"
              type="text"
              className="text-input mono"
              placeholder="e.g. DropShadowFilter_AS3"
              value={swfName}
              onChange={(e) => setSwfName(e.target.value)}
            />
          </div>

          <div className="form-field">
            <label htmlFor="add-swf-category">Functional Category Path</label>
            <input
              id="add-swf-category"
              type="text"
              className="text-input mono"
              placeholder="e.g. filters, timeline_playhead, shapes/fills"
              value={category}
              onChange={(e) => setCategory(e.target.value)}
              list="existing-categories"
            />
            <datalist id="existing-categories">
              {existingCategories.map((c) => (
                <option key={c} value={c} />
              ))}
            </datalist>
            <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>
              Categorize by the specific player feature or action tested (e.g.{' '}
              <code className="mono">filters</code>, <code className="mono">timeline_playhead</code>,{' '}
              <code className="mono">mouse_touch_handling</code>, <code className="mono">shapes</code>) —
              avoid vague buckets like <code className="mono">basics</code> or client/project names like{' '}
              <code className="mono">satprof</code>.
            </span>

            <div className="chip-list" style={{ marginTop: 4 }}>
              {RECOMMENDED_CATEGORIES.map((c) => (
                <button
                  key={c.path}
                  type="button"
                  className={`chip ${category === c.path ? 'active' : ''}`}
                  onClick={() => setCategory(c.path)}
                  title={c.hint}
                >
                  {c.label}
                </button>
              ))}
            </div>
          </div>

          <div className="form-field">
            <label>Tags (optional, multi-feature)</label>
            <div style={{ display: 'flex', gap: 6 }}>
              <input
                type="text"
                className="text-input mono"
                style={{ flex: 1 }}
                placeholder="Add granular tags (e.g. shapes, lines, blendmodes)…"
                value={tagDraft}
                onChange={(e) => setTagDraft(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter') {
                    e.preventDefault();
                    addTag(tagDraft);
                  }
                }}
              />
              <button
                type="button"
                className="btn"
                onClick={() => addTag(tagDraft)}
                disabled={!normalizeTagSlug(tagDraft)}
              >
                <Plus size={13} /> Add
              </button>
            </div>

            {tags.length > 0 && (
              <div className="chip-list" style={{ marginTop: 4 }}>
                {tags.map((tg) => (
                  <span
                    key={tg}
                    className="chip active"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
                  >
                    #{tg}
                    <button
                      type="button"
                      onClick={() => removeTag(tg)}
                      style={{
                        background: 'none',
                        border: 'none',
                        padding: 0,
                        cursor: 'pointer',
                        display: 'inline-flex',
                        color: 'inherit',
                      }}
                    >
                      <X size={11} />
                    </button>
                  </span>
                ))}
              </div>
            )}

            <div className="chip-list" style={{ marginTop: 4 }}>
              {RECOMMENDED_TAGS.slice(0, 8).map((tg) => {
                const active = tags.includes(tg);
                return (
                  <button
                    key={tg}
                    type="button"
                    className={`chip ${active ? 'active' : ''}`}
                    onClick={() => (active ? removeTag(tg) : addTag(tg))}
                  >
                    #{tg}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="modal-footer" style={{ margin: '6px -18px -18px' }}>
            <button type="button" className="btn" onClick={onClose}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={submitting}>
              <Upload size={13} /> {submitting ? 'Uploading…' : 'Upload SWF'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

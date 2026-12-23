import React, { useState } from 'react';
import { Upload, X, AlertTriangle, CheckCircle2, FileCode2 } from 'lucide-react';
import { RECOMMENDED_TAGS } from '../shared/types';
import { addSwfOnServer } from './serverAdapter';
import { TagPicker } from './TagPicker';

interface AddSwfModalProps {
  apiBase: string;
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

/** Uploads an existing compiled SWF (POST /addSwf). Creating a new AS3 test is a separate action. */
export const AddSwfModal: React.FC<AddSwfModalProps> = ({ apiBase, onClose, onAdded }) => {
  const [file, setFile] = useState<File | null>(null);
  const [swfName, setSwfName] = useState('');
  const [tags, setTags] = useState<string[]>([]);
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

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);

    if (!file) {
      setError('Please select a .swf file to upload.');
      return;
    }

    const cleanName = swfName.trim().replace(/\.swf$/i, '');
    if (!cleanName) {
      setError('Test name is required.');
      return;
    }
    if (cleanName.includes('/')) {
      setError('Test name cannot contain slashes; tests are stored flat.');
      return;
    }

    setSubmitting(true);
    try {
      const buf = await file.arrayBuffer();
      const dataBase64 = arrayBufferToBase64(buf);
      const res = await addSwfOnServer(apiBase, {
        name: cleanName,
        dataBase64,
        tags,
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
            <Upload size={16} style={{ color: 'var(--accent)' }} /> Upload Existing SWF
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

          <TagPicker tags={tags} onChange={setTags} label="Tags" suggestions={RECOMMENDED_TAGS} />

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

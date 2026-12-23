import React, { useState } from 'react';
import { Plus, X } from 'lucide-react';
import { normalizeTagSlug } from '../shared/types';

interface TagPickerProps {
  tags: string[];
  onChange: (tags: string[]) => void;
  label: string;
  suggestions: readonly string[];
}

export const TagPicker: React.FC<TagPickerProps> = ({ tags, onChange, label, suggestions }) => {
  const [draft, setDraft] = useState('');

  const addTag = (raw: string) => {
    const slug = normalizeTagSlug(raw);
    if (!slug) return;
    if (!tags.includes(slug)) onChange([...tags, slug]);
    setDraft('');
  };

  const removeTag = (slug: string) => onChange(tags.filter((t) => t !== slug));

  return (
    <div className="form-field">
      <label>{label}</label>
      <div style={{ display: 'flex', gap: 6 }}>
        <input
          type="text"
          className="text-input mono"
          style={{ flex: 1 }}
          placeholder="Add tags (e.g. shapes, lines, blendmodes)…"
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              e.preventDefault();
              addTag(draft);
            }
          }}
        />
        <button type="button" className="btn" onClick={() => addTag(draft)} disabled={!normalizeTagSlug(draft)}>
          <Plus size={13} /> Add
        </button>
      </div>

      {tags.length > 0 && (
        <div className="chip-list" style={{ marginTop: 4 }}>
          {tags.map((tg) => (
            <span key={tg} className="chip active" style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}>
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
                title={`Remove #${tg}`}
              >
                <X size={11} />
              </button>
            </span>
          ))}
        </div>
      )}

      <div className="chip-list" style={{ marginTop: 4 }}>
        {suggestions.slice(0, 8).map((tg) => {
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
  );
};

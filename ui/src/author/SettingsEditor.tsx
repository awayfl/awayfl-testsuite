import React, { useEffect, useState } from 'react';
import { Save, Plus, X, CheckCircle2, AlertTriangle } from 'lucide-react';
import {
  DEFAULT_TEST_SETTINGS,
  RECOMMENDED_TAGS,
  normalizeTagSlug,
  normalizeTags,
} from '../shared/types';
import { saveSettingsOnServer } from './serverAdapter';

interface SettingsEditorProps {
  apiBase: string;
  swfId: string;
  initialSettings: Record<string, unknown>;
  onSaved: () => void;
}

export const SettingsEditor: React.FC<SettingsEditorProps> = ({
  apiBase,
  swfId,
  initialSettings,
  onSaved,
}) => {
  const [onlyTraces, setOnlyTraces] = useState(Boolean(initialSettings.onlyTraces ?? DEFAULT_TEST_SETTINGS.onlyTraces));
  const [snapShotFrames, setSnapShotFrames] = useState(Number(initialSettings.snapShotFrames ?? DEFAULT_TEST_SETTINGS.snapShotFrames));
  const [stopRecAfterFrame, setStopRecAfterFrame] = useState(Number(initialSettings.stopRecAfterFrame ?? DEFAULT_TEST_SETTINGS.stopRecAfterFrame));
  const [recordInput, setRecordInput] = useState(Boolean(initialSettings.recordInput ?? DEFAULT_TEST_SETTINGS.recordInput));
  const [recordMouseMove, setRecordMouseMove] = useState(Boolean(initialSettings.recordMouseMove ?? DEFAULT_TEST_SETTINGS.recordMouseMove));
  const [snapShotOnMouseDown, setSnapShotOnMouseDown] = useState(Boolean(initialSettings.snapShotOnMouseDown ?? DEFAULT_TEST_SETTINGS.snapShotOnMouseDown));
  const [snapShotOnMouseUP, setSnapShotOnMouseUP] = useState(Boolean(initialSettings.snapShotOnMouseUP ?? DEFAULT_TEST_SETTINGS.snapShotOnMouseUP));
  const [tags, setTags] = useState<string[]>(() => normalizeTags(initialSettings.tags));
  const [tagDraft, setTagDraft] = useState('');

  const [saving, setSaving] = useState(false);
  const [feedback, setFeedback] = useState<{ kind: 'success' | 'error'; text: string } | null>(null);

  useEffect(() => {
    setOnlyTraces(Boolean(initialSettings.onlyTraces ?? DEFAULT_TEST_SETTINGS.onlyTraces));
    setSnapShotFrames(Number(initialSettings.snapShotFrames ?? DEFAULT_TEST_SETTINGS.snapShotFrames));
    setStopRecAfterFrame(Number(initialSettings.stopRecAfterFrame ?? DEFAULT_TEST_SETTINGS.stopRecAfterFrame));
    setRecordInput(Boolean(initialSettings.recordInput ?? DEFAULT_TEST_SETTINGS.recordInput));
    setRecordMouseMove(Boolean(initialSettings.recordMouseMove ?? DEFAULT_TEST_SETTINGS.recordMouseMove));
    setSnapShotOnMouseDown(Boolean(initialSettings.snapShotOnMouseDown ?? DEFAULT_TEST_SETTINGS.snapShotOnMouseDown));
    setSnapShotOnMouseUP(Boolean(initialSettings.snapShotOnMouseUP ?? DEFAULT_TEST_SETTINGS.snapShotOnMouseUP));
    setTags(normalizeTags(initialSettings.tags));
    setFeedback(null);
  }, [swfId, initialSettings]);

  const addTag = (raw: string) => {
    const slug = normalizeTagSlug(raw);
    if (!slug) return;
    if (!tags.includes(slug)) {
      setTags((prev) => [...prev, slug]);
    }
    setTagDraft('');
  };

  const removeTag = (slug: string) => {
    setTags((prev) => prev.filter((t) => t !== slug));
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFeedback(null);
    try {
      const payload = {
        onlyTraces,
        snapShotFrames: Number.isFinite(snapShotFrames) ? snapShotFrames : 0,
        stopRecAfterFrame: Number.isFinite(stopRecAfterFrame) ? stopRecAfterFrame : 10,
        recordInput,
        recordMouseMove,
        snapShotOnMouseDown,
        snapShotOnMouseUP,
        tags,
        // keep keys this editor does not show, e.g. settings.baseline (the active baseline choice)
        ...Object.fromEntries(
          Object.entries(initialSettings).filter(([k]) => !(k in DEFAULT_TEST_SETTINGS))
        ),
      };
      const res = await saveSettingsOnServer(apiBase, swfId, payload);
      if (res.ok) {
        setFeedback({ kind: 'success', text: `Saved tests/${swfId}/settings.json` });
        onSaved();
      } else {
        setFeedback({ kind: 'error', text: res.error || 'Failed to save settings' });
      }
    } catch (err) {
      setFeedback({
        kind: 'error',
        text: err instanceof Error ? err.message : String(err),
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <form className="card" onSubmit={handleSave}>
      <div className="card-header">
        <span>Properties &amp; Tags</span>
        <button type="submit" className="btn btn-primary btn-sm" disabled={saving}>
          <Save size={13} /> {saving ? 'Saving…' : 'Save Properties'}
        </button>
      </div>

      <div className="card-body" style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
        {feedback && (
          <div className={`alert-banner ${feedback.kind === 'success' ? 'success' : 'error'}`}>
            {feedback.kind === 'success' ? (
              <CheckCircle2 size={15} style={{ flexShrink: 0, marginTop: 1 }} />
            ) : (
              <AlertTriangle size={15} style={{ flexShrink: 0, marginTop: 1 }} />
            )}
            <span>{feedback.text}</span>
          </div>
        )}

        <div className="form-grid">
          <label className="checkbox-row">
            <input
              type="checkbox"
              checked={onlyTraces}
              onChange={(e) => setOnlyTraces(e.target.checked)}
            />
            <div>
              <div className="mono" style={{ fontWeight: 600 }}>onlyTraces</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>
                Compare trace output only (skip SWF metadata checks)
              </div>
            </div>
          </label>

          <label className="checkbox-row">
            <input
              type="checkbox"
              checked={recordInput}
              onChange={(e) => setRecordInput(e.target.checked)}
            />
            <div>
              <div className="mono" style={{ fontWeight: 600 }}>recordInput</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>
                Record keyboard &amp; mouse events for replay
              </div>
            </div>
          </label>

          <label className="checkbox-row">
            <input
              type="checkbox"
              checked={recordMouseMove}
              onChange={(e) => setRecordMouseMove(e.target.checked)}
            />
            <div>
              <div className="mono" style={{ fontWeight: 600 }}>recordMouseMove</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>
                Capture mousemove events during input recording
              </div>
            </div>
          </label>

          <label className="checkbox-row">
            <input
              type="checkbox"
              checked={snapShotOnMouseDown}
              onChange={(e) => setSnapShotOnMouseDown(e.target.checked)}
            />
            <div>
              <div className="mono" style={{ fontWeight: 600 }}>snapShotOnMouseDown</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>
                Capture visual snapshot on every mousedown
              </div>
            </div>
          </label>

          <label className="checkbox-row">
            <input
              type="checkbox"
              checked={snapShotOnMouseUP}
              onChange={(e) => setSnapShotOnMouseUP(e.target.checked)}
            />
            <div>
              <div className="mono" style={{ fontWeight: 600 }}>snapShotOnMouseUP</div>
              <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>
                Capture visual snapshot on every mouseup
              </div>
            </div>
          </label>
        </div>

        <div className="form-grid">
          <div className="form-field">
            <label className="mono" htmlFor="snapShotFrames">snapShotFrames</label>
            <input
              id="snapShotFrames"
              type="number"
              min={0}
              className="text-input mono"
              value={snapShotFrames}
              onChange={(e) => setSnapShotFrames(Number(e.target.value))}
            />
            <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>
              Take a snapshot every N frames (0 disables interval snapshots)
            </span>
          </div>

          <div className="form-field">
            <label className="mono" htmlFor="stopRecAfterFrame">stopRecAfterFrame</label>
            <input
              id="stopRecAfterFrame"
              type="number"
              min={0}
              className="text-input mono"
              value={stopRecAfterFrame}
              onChange={(e) => setStopRecAfterFrame(Number(e.target.value))}
            />
            <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>
              Stop recording after frame N (0 = manual stop via Ctrl+E)
            </span>
          </div>
        </div>

        <div className="form-field">
          <label>Feature / Action Tags</label>
          <div style={{ display: 'flex', gap: 6 }}>
            <input
              type="text"
              className="text-input mono"
              style={{ flex: 1 }}
              placeholder="Add tag slug (e.g. shapes, blendmodes, filters)…"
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
                    title={`Remove #${tg}`}
                  >
                    <X size={11} />
                  </button>
                </span>
              ))}
            </div>
          )}

          <div style={{ fontSize: 11, color: 'var(--text-muted)', marginTop: 4 }}>
            Quick-pick granular feature tags:
          </div>
          <div className="chip-list">
            {RECOMMENDED_TAGS.map((tg) => {
              const selected = tags.includes(tg);
              return (
                <button
                  key={tg}
                  type="button"
                  className={`chip ${selected ? 'active' : ''}`}
                  onClick={() => (selected ? removeTag(tg) : addTag(tg))}
                >
                  #{tg}
                </button>
              );
            })}
          </div>
        </div>
      </div>
    </form>
  );
};

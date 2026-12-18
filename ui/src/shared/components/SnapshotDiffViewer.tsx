import React, { useState } from 'react';
import { Columns3, SlidersHorizontal, Layers, X, ZoomIn } from 'lucide-react';
import { SnapshotDiffItem } from '../types';
import { StatusBadge } from './StatusBadge';

interface SnapshotDiffViewerProps {
  snapshots: SnapshotDiffItem[];
}

type CompareMode = 'side-by-side' | 'slider' | 'diff';

export const SnapshotDiffViewer: React.FC<SnapshotDiffViewerProps> = ({ snapshots }) => {
  const [mode, setMode] = useState<CompareMode>('side-by-side');
  const [sliderPos, setSliderPos] = useState<Record<number, number>>({});
  const [lightbox, setLightbox] = useState<{ src: string; title: string } | null>(null);

  if (snapshots.length === 0) {
    return (
      <div className="card">
        <div className="card-header">Snapshots</div>
        <div className="card-body" style={{ color: 'var(--text-muted)', textAlign: 'center', padding: 28 }}>
          No snapshots configured for this test.
        </div>
      </div>
    );
  }

  return (
    <>
      <div className="card">
        <div className="card-header">
          <span>Visual Snapshots ({snapshots.length})</span>
          <div className="segmented">
            <button
              type="button"
              className={mode === 'side-by-side' ? 'active' : ''}
              onClick={() => setMode('side-by-side')}
            >
              <Columns3 size={12} /> Side-by-side
            </button>
            <button
              type="button"
              className={mode === 'slider' ? 'active' : ''}
              onClick={() => setMode('slider')}
            >
              <SlidersHorizontal size={12} /> Overlay Slider
            </button>
            <button
              type="button"
              className={mode === 'diff' ? 'active' : ''}
              onClick={() => setMode('diff')}
            >
              <Layers size={12} /> Diff Focus
            </button>
          </div>
        </div>

        <div className="card-body">
          {snapshots.map((snap) => {
            const pct = sliderPos[snap.index] ?? 50;
            const badgeStatus =
              snap.status === 'passed' ? 'passed' : snap.status === 'failed' ? 'failed' : 'untested';

            return (
              <div key={snap.index} className="snap-card">
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    padding: '8px 12px',
                    borderBottom: '1px solid var(--border)',
                    background: 'var(--bg-surface)',
                  }}
                >
                  <div className="mono" style={{ fontSize: 12, fontWeight: 600 }}>
                    Snapshot #{snap.index}
                    {snap.frameIdx !== null && (
                      <span style={{ color: 'var(--text-muted)', fontWeight: 400, marginLeft: 8 }}>
                        Frame {snap.frameIdx}
                      </span>
                    )}
                  </div>
                  <StatusBadge status={badgeStatus} label={snap.status} />
                </div>

                {mode === 'side-by-side' && (
                  <div className="snap-grid">
                    <figure className="snap-fig">
                      <figcaption>Baseline (Recorded)</figcaption>
                      <div
                        className="snap-img-box"
                        onClick={() =>
                          snap.baseline &&
                          setLightbox({ src: snap.baseline, title: `Snapshot #${snap.index} — Baseline` })
                        }
                      >
                        {snap.baseline ? (
                          <img src={snap.baseline} alt={`Baseline snapshot ${snap.index}`} loading="lazy" />
                        ) : (
                          <span style={{ color: 'var(--text-muted)', fontSize: 12 }}>Missing</span>
                        )}
                      </div>
                    </figure>

                    <figure className="snap-fig">
                      <figcaption>Actual (Tested)</figcaption>
                      <div
                        className="snap-img-box"
                        onClick={() =>
                          snap.actual &&
                          setLightbox({ src: snap.actual, title: `Snapshot #${snap.index} — Actual` })
                        }
                      >
                        {snap.actual ? (
                          <img src={snap.actual} alt={`Actual snapshot ${snap.index}`} loading="lazy" />
                        ) : (
                          <span style={{ color: 'var(--text-muted)', fontSize: 12 }}>Not captured</span>
                        )}
                      </div>
                    </figure>

                    {snap.diff && (
                      <figure className="snap-fig">
                        <figcaption style={{ color: 'var(--failed)' }}>Pixel Diff</figcaption>
                        <div
                          className="snap-img-box"
                          onClick={() =>
                            snap.diff &&
                            setLightbox({ src: snap.diff, title: `Snapshot #${snap.index} — Pixel Diff` })
                          }
                        >
                          <img src={snap.diff} alt={`Diff snapshot ${snap.index}`} loading="lazy" />
                        </div>
                      </figure>
                    )}
                  </div>
                )}

                {mode === 'slider' && (
                  <div style={{ padding: 14, display: 'flex', flexDirection: 'column', gap: 10, alignItems: 'center' }}>
                    {snap.baseline && snap.actual ? (
                      <>
                        <div className="slider-compare">
                          <img src={snap.actual} alt="Actual" />
                          <div className="slider-overlay" style={{ width: `${pct}%` }}>
                            <img src={snap.baseline} alt="Baseline" />
                          </div>
                        </div>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10, width: '100%', maxWidth: 420 }}>
                          <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>Baseline</span>
                          <input
                            type="range"
                            min={0}
                            max={100}
                            value={pct}
                            onChange={(e) =>
                              setSliderPos((prev) => ({ ...prev, [snap.index]: Number(e.target.value) }))
                            }
                            style={{ flex: 1 }}
                          />
                          <span style={{ fontSize: 11, color: 'var(--text-muted)' }}>Actual</span>
                        </div>
                      </>
                    ) : (
                      <span style={{ color: 'var(--text-muted)', fontSize: 12 }}>
                        Both baseline and actual images are required for overlay comparison.
                      </span>
                    )}
                  </div>
                )}

                {mode === 'diff' && (
                  <div style={{ padding: 14, display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 10 }}>
                    {snap.diff ? (
                      <div
                        className="snap-img-box"
                        style={{ padding: 6 }}
                        onClick={() =>
                          snap.diff &&
                          setLightbox({ src: snap.diff, title: `Snapshot #${snap.index} — Pixel Diff` })
                        }
                      >
                        <img src={snap.diff} alt={`Pixel diff ${snap.index}`} style={{ maxHeight: 420 }} />
                      </div>
                    ) : (
                      <div style={{ color: 'var(--passed)', fontSize: 12 }}>
                        No pixel differences detected for Snapshot #{snap.index}.
                      </div>
                    )}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>

      {lightbox && (
        <div className="modal-backdrop" onClick={() => setLightbox(null)}>
          <div className="modal-box wide" onClick={(e) => e.stopPropagation()}>
            <div className="modal-header">
              <h3 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                <ZoomIn size={16} /> {lightbox.title}
              </h3>
              <button type="button" className="btn btn-ghost btn-sm" onClick={() => setLightbox(null)}>
                <X size={16} />
              </button>
            </div>
            <div
              className="modal-body"
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                background: 'repeating-conic-gradient(#1f2633 0% 25%, #161b25 0% 50%) 50% / 16px 16px',
              }}
            >
              <img
                src={lightbox.src}
                alt={lightbox.title}
                style={{ maxWidth: '100%', maxHeight: '100%', objectFit: 'contain' }}
              />
            </div>
          </div>
        </div>
      )}
    </>
  );
};

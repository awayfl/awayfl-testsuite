import React, { useMemo, useRef, useState } from 'react';
import { useVirtualizer } from '@tanstack/react-virtual';
import { Columns2, AlignJustify, Filter } from 'lucide-react';
import { FrameDiff } from '../types';

interface TraceDiffViewerProps {
  frames: FrameDiff[];
  recordedFrameCount: number;
  testedFrameCount: number | null;
}

interface FlatTraceRow {
  key: string;
  frameLabel: string;
  recorded: string | null;
  tested: string | null;
  match: boolean;
  isFrameMismatch: boolean;
}

export const TraceDiffViewer: React.FC<TraceDiffViewerProps> = ({
  frames,
  recordedFrameCount,
  testedFrameCount,
}) => {
  const [mode, setMode] = useState<'split' | 'unified'>('split');
  const [onlyMismatches, setOnlyMismatches] = useState(false);
  const scrollRef = useRef<HTMLDivElement | null>(null);

  const allRows = useMemo<FlatTraceRow[]>(() => {
    const out: FlatTraceRow[] = [];
    for (let fi = 0; fi < frames.length; fi++) {
      const f = frames[fi];
      const recIdx = f.recordedFrameIdx;
      const testIdx = f.testedFrameIdx;
      const frameMismatch = recIdx !== testIdx;
      const frameLabel =
        recIdx === testIdx
          ? `F#${recIdx ?? '—'}`
          : `${recIdx ?? '—'}→${testIdx ?? '—'}`;

      if (f.messages.length === 0) {
        out.push({
          key: `f-${fi}-empty`,
          frameLabel,
          recorded: '(no messages)',
          tested: testIdx === null ? null : '(no messages)',
          match: f.match,
          isFrameMismatch: frameMismatch,
        });
        continue;
      }

      for (let mi = 0; mi < f.messages.length; mi++) {
        const m = f.messages[mi];
        out.push({
          key: `f-${fi}-m-${mi}`,
          frameLabel: mi === 0 ? frameLabel : '',
          recorded: m.recorded,
          tested: m.tested,
          match: m.match && !frameMismatch,
          isFrameMismatch: frameMismatch && mi === 0,
        });
      }
    }
    return out;
  }, [frames]);

  const visibleRows = useMemo(() => {
    if (!onlyMismatches) return allRows;
    return allRows.filter((r) => !r.match);
  }, [allRows, onlyMismatches]);

  const mismatchCount = useMemo(
    () => allRows.reduce((acc, r) => acc + (r.match ? 0 : 1), 0),
    [allRows]
  );

  const virtualizer = useVirtualizer({
    count: visibleRows.length,
    getScrollElement: () => scrollRef.current,
    estimateSize: () => (mode === 'unified' ? 46 : 30),
    overscan: 20,
  });

  const frameCountMatch =
    testedFrameCount !== null && recordedFrameCount === testedFrameCount;

  return (
    <div className="card">
      <div className="card-header diff-toolbar">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10, flexWrap: 'wrap' }}>
          <span>Trace Output Diff</span>
          <span
            className={`mini-badge ${
              testedFrameCount === null ? 'untested' : frameCountMatch ? 'passed' : 'failed'
            }`}
          >
            Frames: {recordedFrameCount} rec / {testedFrameCount ?? '—'} test
          </span>
          {mismatchCount > 0 ? (
            <span className="mini-badge failed">{mismatchCount} mismatch{mismatchCount === 1 ? '' : 'es'}</span>
          ) : (
            <span className="mini-badge passed">All matching</span>
          )}
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
          <button
            type="button"
            className={`btn btn-sm ${onlyMismatches ? 'btn-primary' : ''}`}
            onClick={() => setOnlyMismatches((v) => !v)}
          >
            <Filter size={12} />
            {onlyMismatches ? 'Mismatches only' : 'Show mismatches only'}
          </button>

          <div className="segmented">
            <button
              type="button"
              className={mode === 'split' ? 'active' : ''}
              onClick={() => setMode('split')}
            >
              <Columns2 size={12} /> Split
            </button>
            <button
              type="button"
              className={mode === 'unified' ? 'active' : ''}
              onClick={() => setMode('unified')}
            >
              <AlignJustify size={12} /> Unified
            </button>
          </div>
        </div>
      </div>

      {visibleRows.length === 0 ? (
        <div className="card-body" style={{ color: 'var(--text-muted)', textAlign: 'center', padding: 28 }}>
          {allRows.length === 0
            ? 'No trace messages recorded or captured.'
            : 'No mismatches found in trace output.'}
        </div>
      ) : (
        <>
          {mode === 'split' && (
            <div
              className="diff-row-split"
              style={{
                background: 'var(--bg-surface-2)',
                fontSize: 11,
                fontWeight: 600,
                color: 'var(--text-muted)',
                textTransform: 'uppercase',
              }}
            >
              <div className="diff-cell frame-col">Frame</div>
              <div className="diff-cell left">Recorded (Baseline)</div>
              <div className="diff-cell right">Tested (Actual)</div>
            </div>
          )}

          <div ref={scrollRef} className="diff-scroll">
            <div style={{ height: virtualizer.getTotalSize(), position: 'relative', width: '100%' }}>
              {virtualizer.getVirtualItems().map((vItem) => {
                const r = visibleRows[vItem.index];
                if (mode === 'split') {
                  return (
                    <div
                      key={r.key}
                      ref={virtualizer.measureElement}
                      data-index={vItem.index}
                      className={`diff-row-split ${r.match ? 'diff-row-match' : 'diff-row-mismatch'}`}
                      style={{
                        position: 'absolute',
                        top: 0,
                        left: 0,
                        width: '100%',
                        transform: `translateY(${vItem.start}px)`,
                      }}
                    >
                      <div
                        className="diff-cell frame-col"
                        style={r.isFrameMismatch ? { color: 'var(--failed)', fontWeight: 700 } : undefined}
                      >
                        {r.frameLabel}
                      </div>
                      <div className="diff-cell left">
                        {r.recorded ?? <span style={{ color: 'var(--text-muted)' }}>∅</span>}
                      </div>
                      <div className="diff-cell right">
                        {r.tested ?? <span style={{ color: 'var(--text-muted)' }}>∅</span>}
                      </div>
                    </div>
                  );
                }

                return (
                  <div
                    key={r.key}
                    ref={virtualizer.measureElement}
                    data-index={vItem.index}
                    style={{
                      position: 'absolute',
                      top: 0,
                      left: 0,
                      width: '100%',
                      transform: `translateY(${vItem.start}px)`,
                    }}
                  >
                    {r.match ? (
                      <div className="diff-row-unified">
                        <div className="diff-cell frame-col">{r.frameLabel}</div>
                        <div className="diff-cell" style={{ color: 'var(--text-muted)' }}>&nbsp;</div>
                        <div className="diff-cell">{r.recorded ?? ''}</div>
                      </div>
                    ) : (
                      <>
                        {r.recorded !== null && (
                          <div className="diff-row-unified diff-unified-del">
                            <div className="diff-cell frame-col">{r.frameLabel}</div>
                            <div className="diff-cell">-</div>
                            <div className="diff-cell">{r.recorded}</div>
                          </div>
                        )}
                        {r.tested !== null && (
                          <div className="diff-row-unified diff-unified-add">
                            <div className="diff-cell frame-col">{r.recorded === null ? r.frameLabel : ''}</div>
                            <div className="diff-cell">+</div>
                            <div className="diff-cell">{r.tested}</div>
                          </div>
                        )}
                      </>
                    )}
                  </div>
                );
              })}
            </div>
          </div>
        </>
      )}
    </div>
  );
};

import React, { useEffect, useRef, useState } from 'react';
import { ExternalLink, X, Play } from 'lucide-react';

interface PreviewModalProps {
  title: string;
  url: string;
  width?: number | null;
  height?: number | null;
  onClose: () => void;
}

export const PreviewModal: React.FC<PreviewModalProps> = ({ title, url, width, height, onClose }) => {
  const bodyRef = useRef<HTMLDivElement>(null);
  const native = typeof width === 'number' && typeof height === 'number' && width > 0 && height > 0;
  const [scale, setScale] = useState(1);

  // scale down to fit the modal, never up
  useEffect(() => {
    const el = bodyRef.current;
    if (!native || !el) return;
    const update = () => {
      const cw = el.clientWidth;
      const ch = el.clientHeight;
      if (cw > 0 && ch > 0) setScale(Math.min(1, cw / width!, ch / height!));
    };
    update();
    const ro = new ResizeObserver(update);
    ro.observe(el);
    return () => ro.disconnect();
  }, [native, width, height]);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal-box wide" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <h3 style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <Play size={15} style={{ color: 'var(--accent)' }} /> {title}
          </h3>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <a href={url} target="_blank" rel="noreferrer" className="btn btn-sm">
              <ExternalLink size={13} /> Open in New Tab
            </a>
            <button type="button" className="btn btn-ghost btn-sm" onClick={onClose}>
              <X size={16} />
            </button>
          </div>
        </div>
        <div
          ref={bodyRef}
          style={{
            flex: 1,
            minHeight: 0,
            background: '#000',
            position: 'relative',
            overflow: 'hidden',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          {native ? (
            <div
              style={{
                width: Math.round(width! * scale),
                height: Math.round(height! * scale),
                overflow: 'hidden',
                flexShrink: 0,
              }}
            >
              {/* iframe stays at the SWF resolution so snapshots keep the baseline size */}
              <iframe
                src={url}
                title={title}
                width={width!}
                height={height!}
                style={{
                  width,
                  height,
                  border: 'none',
                  display: 'block',
                  transform: `scale(${scale})`,
                  transformOrigin: 'top left',
                }}
              />
            </div>
          ) : (
            <iframe
              src={url}
              title={title}
              style={{ width: '100%', height: '100%', border: 'none', display: 'block' }}
            />
          )}
        </div>
      </div>
    </div>
  );
};

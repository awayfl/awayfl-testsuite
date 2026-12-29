import React from 'react';
import { ExternalLink, X, Play } from 'lucide-react';

interface PreviewModalProps {
  title: string;
  url: string;
  onClose: () => void;
}

export const PreviewModal: React.FC<PreviewModalProps> = ({ title, url, onClose }) => {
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
        <div style={{ flex: 1, background: '#000', position: 'relative' }}>
          <iframe
            src={url}
            title={title}
            style={{ width: '100%', height: '100%', border: 'none', display: 'block' }}
          />
        </div>
      </div>
    </div>
  );
};

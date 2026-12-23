import React, { useEffect, useRef, useState } from 'react';
import { ChevronDown, Eye, Play, Video } from 'lucide-react';

interface DevServerMenuProps {
  /** Runs the selected test's active baseline in the dev-server player. Omit when there is no recording. */
  onRunDevTest?: () => void;
  onRecordDevAway: () => void;
}

/** Small menu for actions that use the webpack dev-server player on port 8081 instead of the built player in bin/. */
export const DevServerMenu: React.FC<DevServerMenuProps> = ({ onRunDevTest, onRecordDevAway }) => {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const onDoc = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', onDoc);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDoc);
      document.removeEventListener('keydown', onKey);
    };
  }, [open]);

  const pick = (fn: () => void) => () => {
    setOpen(false);
    fn();
  };

  return (
    <div className="dev-menu" ref={ref}>
      <button
        type="button"
        className="btn"
        onClick={() => setOpen((v) => !v)}
        aria-haspopup="menu"
        aria-expanded={open}
        title="Actions that use the dev server on port 8081"
      >
        <Eye size={13} /> Dev Server <ChevronDown size={12} />
      </button>
      {open && (
        <div className="dev-menu-list" role="menu">
          <div className="dev-menu-note">Uses the dev server on port 8081</div>
          {onRunDevTest && (
            <button type="button" role="menuitem" className="dev-menu-item" onClick={pick(onRunDevTest)}>
              <Play size={13} /> Run Dev Test
            </button>
          )}
          <button type="button" role="menuitem" className="dev-menu-item" onClick={pick(onRecordDevAway)}>
            <Video size={13} /> Record Dev Away
          </button>
        </div>
      )}
    </div>
  );
};

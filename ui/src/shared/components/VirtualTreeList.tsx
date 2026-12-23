import React, { useRef } from 'react';
import { useVirtualizer } from '@tanstack/react-virtual';
import { FileCode2 } from 'lucide-react';
import { Selection } from '../types';

import { TestRow, rowTags } from '../testRows';
import { StatusIcon } from './StatusBadge';

interface VirtualTreeListProps {
  rows: TestRow[];
  selectedSwfId: string | undefined;
  onSelect: (sel: Selection) => void;
}

export const VirtualTreeList: React.FC<VirtualTreeListProps> = ({ rows, selectedSwfId, onSelect }) => {
  const parentRef = useRef<HTMLDivElement | null>(null);

  const virtualizer = useVirtualizer({
    count: rows.length,
    getScrollElement: () => parentRef.current,
    estimateSize: () => 32,
    overscan: 16,
  });

  if (rows.length === 0) {
    return (
      <div className="empty-state" style={{ padding: '40px 16px' }}>
        <div style={{ fontWeight: 600, color: 'var(--text-primary)' }}>No matching tests</div>
        <div style={{ fontSize: 12 }}>Try adjusting your search query or filters.</div>
      </div>
    );
  }

  return (
    <div ref={parentRef} className="tree-scroll" role="list" aria-label="Tests">
      <div style={{ height: virtualizer.getTotalSize(), width: '100%', position: 'relative' }}>
        {virtualizer.getVirtualItems().map((vRow) => {
          const row = rows[vRow.index];
          const { swf, result } = row;
          const isSelected = selectedSwfId === swf.id;
          const tags = rowTags(row);
          const asVersion = swf.meta.asVersion ?? result?.asVersion ?? null;
          return (
            <div
              key={swf.id}
              role="listitem"
              className={`tree-row kind-test ${isSelected ? 'selected' : ''}`}
              style={{
                height: vRow.size,
                transform: `translateY(${vRow.start}px)`,
                paddingLeft: 12,
              }}
              onClick={() => onSelect({ kind: 'swf', id: swf.id })}
              title={result?.message ? `${swf.id} — ${result.message}` : swf.id}
            >
              <StatusIcon status={row.status} size={13} />
              <span className="row-label">
                <strong style={{ color: 'var(--text-primary)', fontWeight: 500 }}>{swf.name}</strong>
                {tags.length > 0 && (
                  <span className="row-sub mono" style={{ opacity: 0.75 }}>
                    {tags.map((tg) => `#${tg}`).join(' ')}
                  </span>
                )}
                {result?.message && row.status !== 'passed' && (
                  <span className="row-sub" style={{ color: 'var(--failed)' }}>
                    {result.message}
                  </span>
                )}
              </span>
              {asVersion && <span className={`mini-badge as${asVersion}`}>AS{asVersion}</span>}
            </div>
          );
        })}
      </div>
    </div>
  );
};

import React from 'react';
import { SwfInfo } from '../types';

interface SwfMetaTableProps {
  header: SwfInfo | null;
  recorded: SwfInfo | null;
  tested: SwfInfo | null;
}

const FIELDS: { key: keyof SwfInfo; label: string; fmt?: (v: number) => string }[] = [
  { key: 'asVersion', label: 'ActionScript', fmt: (v) => `AS${v}` },
  { key: 'swfVersion', label: 'SWF Version', fmt: (v) => `v${v}` },
  { key: 'frameRate', label: 'Frame Rate', fmt: (v) => `${v} fps` },
  { key: 'width', label: 'Stage Width', fmt: (v) => `${v} px` },
  { key: 'height', label: 'Stage Height', fmt: (v) => `${v} px` },
];

export const SwfMetaTable: React.FC<SwfMetaTableProps> = ({ header, recorded, tested }) => {
  if (!header && !recorded && !tested) {
    return (
      <div style={{ color: 'var(--text-muted)', fontSize: 12 }}>
        No SWF metadata available for this test.
      </div>
    );
  }

  return (
    <div className="table-scroll">
    <table className="data-table">
      <thead>
        <tr>
          <th>Property</th>
          <th>SWF Header</th>
          <th>Recorded</th>
          <th>Tested</th>
        </tr>
      </thead>
      <tbody>
        {FIELDS.map(({ key, label, fmt }) => {
          const hVal = header?.[key] ?? null;
          const rVal = recorded?.[key] ?? null;
          const tVal = tested?.[key] ?? null;
          const mismatch = rVal !== null && tVal !== null && rVal !== tVal;
          const match = rVal !== null && tVal !== null && rVal === tVal;

          const show = (v: number | null) => (v === null ? '—' : fmt ? fmt(v) : String(v));

          return (
            <tr key={key}>
              <td style={{ color: 'var(--text-secondary)', fontWeight: 500 }}>{label}</td>
              <td className="mono">{show(hVal)}</td>
              <td className="mono">{show(rVal)}</td>
              <td className={mismatch ? 'cell-mismatch' : match ? 'cell-match' : 'mono'}>
                {show(tVal)}
              </td>
            </tr>
          );
        })}
      </tbody>
    </table>
    </div>
  );
};

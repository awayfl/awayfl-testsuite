import React from 'react';
import { CheckCircle2, XCircle, AlertTriangle, Circle } from 'lucide-react';
import { Status } from '../types';

export const StatusIcon: React.FC<{ status: Status; size?: number }> = ({ status, size = 14 }) => {
  switch (status) {
    case 'passed':
      return <CheckCircle2 size={size} style={{ color: 'var(--passed)', flexShrink: 0 }} />;
    case 'failed':
      return <XCircle size={size} style={{ color: 'var(--failed)', flexShrink: 0 }} />;
    case 'error':
      return <AlertTriangle size={size} style={{ color: 'var(--error)', flexShrink: 0 }} />;
    case 'untested':
      return <Circle size={size} style={{ color: 'var(--untested)', flexShrink: 0 }} />;
  }
};

export const StatusBadge: React.FC<{ status: Status; label?: string }> = ({ status, label }) => {
  return (
    <span className={`status-badge ${status}`}>
      <StatusIcon status={status} size={12} />
      {label ?? status}
    </span>
  );
};

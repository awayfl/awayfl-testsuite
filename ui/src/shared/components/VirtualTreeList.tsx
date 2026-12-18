import React, { useMemo, useRef } from 'react';
import { useVirtualizer } from '@tanstack/react-virtual';
import { ChevronRight, ChevronDown, Folder, FolderOpen, FileCode2 } from 'lucide-react';
import {
  Counts,
  FilterState,
  Selection,
  SwfEntry,
  TestEntry,
  addStatusToCounts,
  emptyCounts,
  formatCategoryLabel,
  formatCategorySegment,
} from '../types';
import { StatusIcon } from './StatusBadge';

export type FlatRow =
  | {
      kind: 'category';
      key: string;
      path: string;
      label: string;
      depth: number;
      counts: Counts;
      collapsed: boolean;
    }
  | {
      kind: 'swf';
      key: string;
      swf: SwfEntry;
      depth: number;
      counts: Counts;
      testCount: number;
      collapsed: boolean;
    }
  | {
      kind: 'test';
      key: string;
      test: TestEntry;
      swfName: string;
      depth: number;
    };

interface CategoryTreeNode {
  path: string;
  segment: string;
  children: Map<string, CategoryTreeNode>;
  swfs: SwfEntry[];
  counts: Counts;
}

function getOrCreateCatNode(root: CategoryTreeNode, catPath: string): CategoryTreeNode {
  const parts = catPath.split('/').filter(Boolean);
  let cur = root;
  let acc = '';
  for (const part of parts) {
    acc = acc ? `${acc}/${part}` : part;
    let next = cur.children.get(part);
    if (!next) {
      next = { path: acc, segment: part, children: new Map(), swfs: [], counts: emptyCounts() };
      cur.children.set(part, next);
    }
    cur = next;
  }
  return cur;
}

interface VirtualTreeListProps {
  swfs: SwfEntry[];
  tests: TestEntry[];
  filters: FilterState;
  selection: Selection;
  collapsedSet: Set<string>;
  onToggleCollapse: (key: string) => void;
  onSelect: (sel: Selection) => void;
  showEmptySwfs?: boolean;
}

export const VirtualTreeList: React.FC<VirtualTreeListProps> = ({
  swfs,
  tests,
  filters,
  selection,
  collapsedSet,
  onToggleCollapse,
  onSelect,
  showEmptySwfs = false,
}) => {
  const parentRef = useRef<HTMLDivElement | null>(null);

  const swfById = useMemo(() => {
    const map = new Map<string, SwfEntry>();
    for (const s of swfs) map.set(s.id, s);
    return map;
  }, [swfs]);

  const rows: FlatRow[] = useMemo(() => {
    if (filters.view === 'flat') {
      return tests.map((t) => ({
        kind: 'test' as const,
        key: `test:${t.id}`,
        test: t,
        swfName: swfById.get(t.swfId)?.name ?? t.swfId,
        depth: 0,
      }));
    }

    // Group filtered tests by swfId
    const testsBySwf = new Map<string, TestEntry[]>();
    for (const t of tests) {
      let arr = testsBySwf.get(t.swfId);
      if (!arr) {
        arr = [];
        testsBySwf.set(t.swfId, arr);
      }
      arr.push(t);
    }

    const qLower = filters.q.trim().toLowerCase();
    const hasFilter =
      Boolean(qLower) ||
      filters.status !== 'all' ||
      Boolean(filters.category) ||
      filters.asVersion !== 'all' ||
      filters.recordedWith !== 'all' ||
      filters.tags.length > 0;

    // Build nested category tree
    const root: CategoryTreeNode = {
      path: '',
      segment: '',
      children: new Map(),
      swfs: [],
      counts: emptyCounts(),
    };

    for (const swf of swfs) {
      const swfTests = testsBySwf.get(swf.id) ?? [];
      const includeEmpty =
        showEmptySwfs &&
        swfTests.length === 0 &&
        filters.status === 'all' &&
        filters.recordedWith === 'all' &&
        filters.tags.length === 0 &&
        (!filters.category ||
          swf.category === filters.category ||
          swf.category.startsWith(`${filters.category}/`)) &&
        (filters.asVersion === 'all' || String(swf.meta.asVersion) === filters.asVersion) &&
        (!qLower ||
          swf.name.toLowerCase().includes(qLower) ||
          swf.id.toLowerCase().includes(qLower) ||
          swf.category.toLowerCase().includes(qLower));

      if (swfTests.length === 0 && !includeEmpty) continue;

      const node = getOrCreateCatNode(root, swf.category || 'uncategorized');
      node.swfs.push(swf);
      for (const t of swfTests) {
        addStatusToCounts(node.counts, t.status);
      }
    }

    // Propagate child counts up to parent categories
    const aggregateCounts = (node: CategoryTreeNode): Counts => {
      const total = { ...node.counts };
      for (const child of node.children.values()) {
        const c = aggregateCounts(child);
        total.total += c.total;
        total.passed += c.passed;
        total.failed += c.failed;
        total.error += c.error;
        total.untested += c.untested;
      }
      node.counts = total;
      return total;
    };
    aggregateCounts(root);

    const out: FlatRow[] = [];
    const autoExpand = hasFilter && tests.length <= 250;

    const walk = (node: CategoryTreeNode, depth: number) => {
      const childNodes = Array.from(node.children.values()).sort((a, b) =>
        a.path.localeCompare(b.path)
      );
      for (const child of childNodes) {
        const catKey = `cat:${child.path}`;
        const isCollapsed = !autoExpand && collapsedSet.has(catKey);
        out.push({
          kind: 'category',
          key: catKey,
          path: child.path,
          label: formatCategorySegment(child.segment),
          depth,
          counts: child.counts,
          collapsed: isCollapsed,
        });
        if (!isCollapsed) {
          walk(child, depth + 1);
        }
      }

      const sortedSwfs = [...node.swfs].sort((a, b) => a.name.localeCompare(b.name));
      for (const swf of sortedSwfs) {
        const swfTests = testsBySwf.get(swf.id) ?? [];
        const swfCounts = emptyCounts();
        for (const t of swfTests) addStatusToCounts(swfCounts, t.status);

        const swfKey = `swf:${swf.id}`;
        const isCollapsed = !autoExpand && collapsedSet.has(swfKey);
        out.push({
          kind: 'swf',
          key: swfKey,
          swf,
          depth,
          counts: swfCounts,
          testCount: swfTests.length,
          collapsed: isCollapsed,
        });

        if (!isCollapsed) {
          for (const t of swfTests) {
            out.push({
              kind: 'test',
              key: `test:${t.id}`,
              test: t,
              swfName: swf.name,
              depth: depth + 1,
            });
          }
        }
      }
    };

    walk(root, 0);
    return out;
  }, [swfs, tests, filters, collapsedSet, swfById, showEmptySwfs]);

  const virtualizer = useVirtualizer({
    count: rows.length,
    getScrollElement: () => parentRef.current,
    estimateSize: (idx) => (rows[idx]?.kind === 'category' ? 34 : 32),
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
    <div ref={parentRef} className="tree-scroll" role="tree" aria-label="Test suite tree">
      <div style={{ height: virtualizer.getTotalSize(), width: '100%', position: 'relative' }}>
        {virtualizer.getVirtualItems().map((vRow) => {
          const row = rows[vRow.index];
          const indentPx = row.depth * 16 + 10;

          if (row.kind === 'category') {
            return (
              <div
                key={row.key}
                className="tree-row kind-category"
                style={{
                  height: vRow.size,
                  transform: `translateY(${vRow.start}px)`,
                  paddingLeft: indentPx,
                }}
                onClick={() => onToggleCollapse(row.key)}
                title={`Category path: ${row.path}`}
              >
                {row.collapsed ? (
                  <ChevronRight size={14} style={{ color: 'var(--text-muted)', flexShrink: 0 }} />
                ) : (
                  <ChevronDown size={14} style={{ color: 'var(--text-muted)', flexShrink: 0 }} />
                )}
                {row.collapsed ? (
                  <Folder size={14} style={{ color: 'var(--accent)', flexShrink: 0 }} />
                ) : (
                  <FolderOpen size={14} style={{ color: 'var(--accent)', flexShrink: 0 }} />
                )}
                <span className="row-label">
                  {row.label}
                  <span className="row-sub mono">{row.path}</span>
                </span>
                <span className="mini-counts">
                  {row.counts.passed > 0 && (
                    <span className="mini-badge passed">{row.counts.passed}</span>
                  )}
                  {row.counts.failed > 0 && (
                    <span className="mini-badge failed">{row.counts.failed}</span>
                  )}
                  {row.counts.error > 0 && (
                    <span className="mini-badge error">{row.counts.error}</span>
                  )}
                  {row.counts.untested > 0 && (
                    <span className="mini-badge untested">{row.counts.untested}</span>
                  )}
                </span>
              </div>
            );
          }

          if (row.kind === 'swf') {
            const isSelected = selection?.kind === 'swf' && selection.id === row.swf.id;
            return (
              <div
                key={row.key}
                className={`tree-row kind-swf ${isSelected ? 'selected' : ''}`}
                style={{
                  height: vRow.size,
                  transform: `translateY(${vRow.start}px)`,
                  paddingLeft: indentPx,
                }}
                onClick={() => onSelect({ kind: 'swf', id: row.swf.id })}
                title={row.swf.id}
              >
                <span
                  onClick={(e) => {
                    e.stopPropagation();
                    onToggleCollapse(row.key);
                  }}
                  style={{ display: 'inline-flex', alignItems: 'center', padding: 2 }}
                >
                  {row.testCount > 0 ? (
                    row.collapsed ? (
                      <ChevronRight size={13} style={{ color: 'var(--text-muted)' }} />
                    ) : (
                      <ChevronDown size={13} style={{ color: 'var(--text-muted)' }} />
                    )
                  ) : (
                    <span style={{ width: 13 }} />
                  )}
                </span>
                <FileCode2 size={14} style={{ color: 'var(--text-secondary)', flexShrink: 0 }} />
                <span className="row-label">
                  {row.swf.name}
                  {row.swf.tags && row.swf.tags.length > 0 && (
                    <span className="row-sub mono" style={{ opacity: 0.75 }}>
                      {row.swf.tags.slice(0, 2).map((tg) => `#${tg}`).join(' ')}
                    </span>
                  )}
                </span>
                {row.swf.meta.asVersion && (
                  <span className={`mini-badge as${row.swf.meta.asVersion}`}>
                    AS{row.swf.meta.asVersion}
                  </span>
                )}
                <span className="mini-counts">
                  {row.counts.failed > 0 && (
                    <span className="mini-badge failed">{row.counts.failed}</span>
                  )}
                  {row.counts.error > 0 && (
                    <span className="mini-badge error">{row.counts.error}</span>
                  )}
                  {row.counts.passed > 0 && row.counts.failed === 0 && row.counts.error === 0 && (
                    <span className="mini-badge passed">{row.counts.passed}</span>
                  )}
                  {row.testCount === 0 && <span className="mini-badge untested">0</span>}
                </span>
              </div>
            );
          }

          const isSelected = selection?.kind === 'test' && selection.id === row.test.id;
          const isFlat = filters.view === 'flat';
          return (
            <div
              key={row.key}
              className={`tree-row kind-test ${isSelected ? 'selected' : ''}`}
              style={{
                height: vRow.size,
                transform: `translateY(${vRow.start}px)`,
                paddingLeft: isFlat ? 12 : indentPx + 14,
              }}
              onClick={() => onSelect({ kind: 'test', id: row.test.id })}
              title={row.test.message ? `${row.test.id} — ${row.test.message}` : row.test.id}
            >
              <StatusIcon status={row.test.status} size={13} />
              <span className="row-label">
                {isFlat ? (
                  <>
                    <strong style={{ color: 'var(--text-primary)', fontWeight: 500 }}>
                      {row.swfName}
                    </strong>
                    <span className="row-sub mono">{row.test.name}</span>
                    <span className="row-sub">{formatCategoryLabel(row.test.category)}</span>
                  </>
                ) : (
                  <>
                    <span className="mono" style={{ color: 'var(--text-primary)' }}>
                      {row.test.name}
                    </span>
                    {row.test.message && (
                      <span className="row-sub" style={{ color: 'var(--failed)' }}>
                        {row.test.message}
                      </span>
                    )}
                  </>
                )}
              </span>
              {row.test.asVersion && isFlat && (
                <span className={`mini-badge as${row.test.asVersion}`}>AS{row.test.asVersion}</span>
              )}
              <span
                className="mono"
                style={{ fontSize: 10, color: 'var(--text-muted)', flexShrink: 0 }}
              >
                {row.test.recordedWith === 'flashplayer' ? 'FP' : 'Away'}
              </span>
            </div>
          );
        })}
      </div>
    </div>
  );
};

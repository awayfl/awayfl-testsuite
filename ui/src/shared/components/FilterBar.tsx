import React, { useEffect, useState } from 'react';
import { Search, X, FolderTree, List, ChevronsUpDown, Tag } from 'lucide-react';
import { CategoryEntry, FilterState, TagEntry, formatCategoryLabel } from '../types';

interface FilterBarProps {
  filters: FilterState;
  categories: CategoryEntry[];
  tags: TagEntry[];
  matchedTests: number;
  totalTests: number;
  onChange: (next: FilterState) => void;
  onExpandAll?: () => void;
  onCollapseAll?: () => void;
}

export const FilterBar: React.FC<FilterBarProps> = ({
  filters,
  categories,
  tags,
  matchedTests,
  totalTests,
  onChange,
  onExpandAll,
  onCollapseAll,
}) => {
  const [searchDraft, setSearchDraft] = useState(filters.q);
  const [showAllTags, setShowAllTags] = useState(false);

  useEffect(() => {
    setSearchDraft(filters.q);
  }, [filters.q]);

  useEffect(() => {
    const id = window.setTimeout(() => {
      if (searchDraft !== filters.q) {
        onChange({ ...filters, q: searchDraft });
      }
    }, 150);
    return () => window.clearTimeout(id);
  }, [searchDraft, filters, onChange]);

  const toggleTag = (tagName: string) => {
    const exists = filters.tags.includes(tagName);
    const nextTags = exists
      ? filters.tags.filter((t) => t !== tagName)
      : [...filters.tags, tagName];
    onChange({ ...filters, tags: nextTags });
  };

  const hasActiveFilter =
    Boolean(filters.q) ||
    filters.status !== 'all' ||
    Boolean(filters.category) ||
    filters.asVersion !== 'all' ||
    filters.recordedWith !== 'all' ||
    filters.tags.length > 0;

  const visibleTags = showAllTags ? tags : tags.slice(0, 8);

  return (
    <div className="filter-bar">
      <div className="search-input-wrap">
        <Search size={14} />
        <input
          type="text"
          className="search-input"
          placeholder="Search tests, SWFs, tags, categories, errors…"
          value={searchDraft}
          onChange={(e) => setSearchDraft(e.target.value)}
          aria-label="Search tests"
        />
        {searchDraft && (
          <button
            type="button"
            className="search-clear"
            onClick={() => {
              setSearchDraft('');
              onChange({ ...filters, q: '' });
            }}
            title="Clear search"
          >
            <X size={13} />
          </button>
        )}
      </div>

      <div className="filter-row">
        <select
          className="filter-select"
          value={filters.category}
          onChange={(e) => onChange({ ...filters, category: e.target.value })}
          aria-label="Filter by category"
        >
          <option value="">All Categories ({categories.length})</option>
          {categories.map((cat) => (
            <option key={cat.path} value={cat.path}>
              {formatCategoryLabel(cat.path)} ({cat.counts.total})
            </option>
          ))}
        </select>

        <select
          className="filter-select"
          style={{ maxWidth: 86 }}
          value={filters.asVersion}
          onChange={(e) => onChange({ ...filters, asVersion: e.target.value as FilterState['asVersion'] })}
          aria-label="Filter by AS version"
        >
          <option value="all">All AS</option>
          <option value="2">AS2</option>
          <option value="3">AS3</option>
        </select>

        <select
          className="filter-select"
          style={{ maxWidth: 112 }}
          value={filters.recordedWith}
          onChange={(e) =>
            onChange({ ...filters, recordedWith: e.target.value as FilterState['recordedWith'] })
          }
          aria-label="Filter by recorder"
        >
          <option value="all">All Recorders</option>
          <option value="awayfl">AwayFL</option>
          <option value="flashplayer">Flash Player</option>
        </select>
      </div>

      {tags.length > 0 && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 6 }}>
            <span
              style={{
                display: 'inline-flex',
                alignItems: 'center',
                gap: 4,
                fontSize: 11,
                color: 'var(--text-muted)',
              }}
            >
              <Tag size={11} /> Tags
              {filters.tags.length > 0 && (
                <strong style={{ color: 'var(--accent-hover)' }}>({filters.tags.length})</strong>
              )}
            </span>

            <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
              {filters.tags.length > 0 && (
                <button
                  type="button"
                  className="btn btn-ghost btn-sm"
                  style={{ padding: '1px 5px', fontSize: 10 }}
                  onClick={() => onChange({ ...filters, tags: [] })}
                >
                  Clear tags
                </button>
              )}
              <div className="segmented" title="Tag match mode">
                <button
                  type="button"
                  className={filters.tagMode === 'any' ? 'active' : ''}
                  style={{ padding: '1px 6px', fontSize: 10 }}
                  onClick={() => onChange({ ...filters, tagMode: 'any' })}
                >
                  Any
                </button>
                <button
                  type="button"
                  className={filters.tagMode === 'all' ? 'active' : ''}
                  style={{ padding: '1px 6px', fontSize: 10 }}
                  onClick={() => onChange({ ...filters, tagMode: 'all' })}
                >
                  All
                </button>
              </div>
            </div>
          </div>

          <div className="chip-list">
            {visibleTags.map((tg) => {
              const active = filters.tags.includes(tg.name);
              return (
                <button
                  key={tg.name}
                  type="button"
                  className={`chip ${active ? 'active' : ''}`}
                  onClick={() => toggleTag(tg.name)}
                  title={`${tg.name}: ${tg.counts.passed} passed, ${tg.counts.failed} failed`}
                >
                  #{tg.name} <span className="mono" style={{ opacity: 0.7 }}>{tg.counts.total}</span>
                </button>
              );
            })}
            {tags.length > 8 && (
              <button
                type="button"
                className="chip"
                onClick={() => setShowAllTags((v) => !v)}
              >
                {showAllTags ? 'Less' : `+${tags.length - 8} more`}
              </button>
            )}
          </div>
        </div>
      )}

      <div className="filter-meta-row">
        <span>
          Showing <strong style={{ color: 'var(--text-primary)' }}>{matchedTests.toLocaleString()}</strong> of{' '}
          {totalTests.toLocaleString()} tests
          {hasActiveFilter && (
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              style={{ marginLeft: 6, padding: '1px 6px' }}
              onClick={() => {
                setSearchDraft('');
                onChange({
                  ...filters,
                  q: '',
                  status: 'all',
                  category: '',
                  asVersion: 'all',
                  recordedWith: 'all',
                  tags: [],
                });
              }}
            >
              Reset
            </button>
          )}
        </span>

        <div style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
          {filters.view === 'tree' && onExpandAll && onCollapseAll && (
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              style={{ padding: '2px 5px' }}
              onClick={onExpandAll}
              title="Expand all folders"
            >
              <ChevronsUpDown size={12} />
            </button>
          )}
          <div className="segmented" role="group" aria-label="View mode">
            <button
              type="button"
              className={filters.view === 'tree' ? 'active' : ''}
              onClick={() => onChange({ ...filters, view: 'tree' })}
              title="Tree view"
            >
              <FolderTree size={12} /> Tree
            </button>
            <button
              type="button"
              className={filters.view === 'flat' ? 'active' : ''}
              onClick={() => onChange({ ...filters, view: 'flat' })}
              title="Flat list view"
            >
              <List size={12} /> Flat
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

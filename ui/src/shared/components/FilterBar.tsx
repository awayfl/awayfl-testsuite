import React, { useEffect, useId, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { Search, X, Tag } from 'lucide-react';
import { FilterState, TagEntry } from '../types';
import { parseSearch, replaceTermWithTag, resolveSearchTerm, suggestTags, termAtCaret } from '../search';

interface FilterBarProps {
  filters: FilterState;
  tags: TagEntry[];
  matchedTests: number;
  totalTests: number;
  onChange: (next: FilterState) => void;
}

export const FilterBar: React.FC<FilterBarProps> = ({
  filters,
  tags,
  matchedTests,
  totalTests,
  onChange,
}) => {
  const [searchDraft, setSearchDraft] = useState(filters.q);
  const [showAllTags, setShowAllTags] = useState(false);
  const [caret, setCaret] = useState(filters.q.length);
  const [suggestOpen, setSuggestOpen] = useState(false);
  const [navigation, setNavigation] = useState<{ key: string; index: number } | null>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const listRef = useRef<HTMLUListElement>(null);
  const pendingCaret = useRef<number | null>(null);
  const id = useId();
  const listId = id + '-tags';
  const termsId = id + '-terms';

  useEffect(() => {
    setSearchDraft(filters.q);
  }, [filters.q]);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      if (searchDraft !== filters.q) {
        onChange({ ...filters, q: searchDraft });
      }
    }, 150);
    return () => window.clearTimeout(timer);
  }, [searchDraft, filters, onChange]);

  useLayoutEffect(() => {
    if (pendingCaret.current === null || !inputRef.current) return;
    const pos = pendingCaret.current;
    pendingCaret.current = null;
    inputRef.current.focus({ preventScroll: true });
    inputRef.current.setSelectionRange(pos, pos);
  });

  const current = termAtCaret(searchDraft, caret);
  const terms = useMemo(() => parseSearch(searchDraft), [searchDraft]);
  const knownTagNames = useMemo(() => tags.map((t) => t.name.toLowerCase()), [tags]);
  const suggestions = useMemo(() => {
    const otherTerms = parseSearch(
      searchDraft.slice(0, current.start) + ' ' + searchDraft.slice(current.end),
    );
    const used = otherTerms.filter((t) => t.kind === 'tag' && t.value).map((t) => t.value);
    return suggestTags(tags, current.text, used);
  }, [tags, searchDraft, current.start, current.end, current.text]);

  const open = suggestOpen && suggestions.length > 0;
  const suggestionKey = current.start + ':' + searchDraft;
  // Plain words search names, so Enter keeps them unless the user navigates to a tag.
  const defaultIndex = current.text.startsWith('#') ? 0 : -1;
  const activeIndex =
    navigation && navigation.key === suggestionKey && navigation.index < suggestions.length
      ? navigation.index
      : defaultIndex;
  const activeId = open && activeIndex >= 0 ? listId + '-' + activeIndex : undefined;

  useEffect(() => {
    if (!activeId || !listRef.current) return;
    const list = listRef.current;
    const option = document.getElementById(activeId);
    if (!option) return;
    if (option.offsetTop < list.scrollTop) {
      list.scrollTop = option.offsetTop;
    } else if (option.offsetTop + option.offsetHeight > list.scrollTop + list.clientHeight) {
      list.scrollTop = option.offsetTop + option.offsetHeight - list.clientHeight;
    }
  }, [activeId, suggestionKey]);

  const closeSuggestions = () => {
    setSuggestOpen(false);
    setNavigation(null);
  };

  const updateCaret = (el: HTMLInputElement, reopen: boolean) => {
    const pos = el.selectionStart ?? el.value.length;
    if (pos !== caret) {
      setCaret(pos);
      if (reopen) {
        setSuggestOpen(true);
        setNavigation(null);
      }
    }
  };

  const openAtCaret = (el: HTMLInputElement) => {
    setCaret(el.selectionStart ?? el.value.length);
    setSuggestOpen(true);
  };

  const selectSuggestion = (tag: string) => {
    const el = inputRef.current;
    const next = replaceTermWithTag(searchDraft, el?.selectionStart ?? caret, tag);
    pendingCaret.current = next.caret;
    setSearchDraft(next.query);
    setCaret(next.caret);
    closeSuggestions();
    if (el) {
      el.focus({ preventScroll: true });
    }
    if (next.query !== filters.q) onChange({ ...filters, q: next.query });
  };

  const onSearchKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.nativeEvent.isComposing) return;
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      if (suggestions.length === 0) return;
      e.preventDefault();
      e.stopPropagation();
      let index: number;
      if (!open) {
        index = e.key === 'ArrowDown' ? 0 : suggestions.length - 1;
        setSuggestOpen(true);
      } else if (e.key === 'ArrowDown') {
        index = activeIndex < 0 ? 0 : (activeIndex + 1) % suggestions.length;
      } else {
        index = activeIndex <= 0 ? suggestions.length - 1 : activeIndex - 1;
      }
      setNavigation({ key: suggestionKey, index });
      return;
    }
    if (!open) return;
    if (
      (e.key === 'Enter' || (e.key === 'Tab' && !e.shiftKey)) &&
      !e.altKey && !e.ctrlKey && !e.metaKey &&
      activeIndex >= 0
    ) {
      e.preventDefault();
      e.stopPropagation();
      selectSuggestion(suggestions[activeIndex].name);
    } else if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      closeSuggestions();
    } else if (e.key === 'Enter') {
      closeSuggestions();
    }
  };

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
    filters.asVersion !== 'all' ||
    filters.tags.length > 0;

  const visibleTags = showAllTags ? tags : tags.slice(0, 8);

  return (
    <div className="filter-bar">
      <div
        className="search-input-wrap"
        onBlur={(e) => {
          if (!e.currentTarget.contains(e.relatedTarget as Node | null)) closeSuggestions();
        }}
      >
        <Search size={14} />
        <input
          ref={inputRef}
          type="text"
          className="search-input"
          placeholder="Search test names or #tags…"
          value={searchDraft}
          role="combobox"
          aria-label="Search tests"
          aria-autocomplete="list"
          aria-expanded={open}
          aria-controls={open ? listId : undefined}
          aria-activedescendant={activeId}
          aria-describedby={termsId}
          autoComplete="off"
          autoCapitalize="off"
          spellCheck={false}
          onChange={(e) => {
            setSearchDraft(e.target.value);
            setCaret(e.target.selectionStart ?? e.target.value.length);
            setSuggestOpen(true);
            setNavigation(null);
          }}
          onFocus={(e) => openAtCaret(e.currentTarget)}
          onClick={(e) => openAtCaret(e.currentTarget)}
          onSelect={(e) => {
            if (pendingCaret.current === null) updateCaret(e.currentTarget, true);
          }}
          onKeyUp={(e) => {
            if (['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(e.key)) {
              updateCaret(e.currentTarget, true);
            }
          }}
          onKeyDown={onSearchKeyDown}
        />
        {searchDraft && (
          <button
            type="button"
            className="search-clear"
            onMouseDown={(e) => e.preventDefault()}
            onClick={() => {
              pendingCaret.current = 0;
              closeSuggestions();
              setCaret(0);
              setSearchDraft('');
              onChange({ ...filters, q: '' });
              inputRef.current?.focus({ preventScroll: true });
            }}
            title="Clear search"
            aria-label="Clear search"
          >
            <X size={13} />
          </button>
        )}
        {open && (
          <div
            className="search-suggestions"
            onMouseDown={(e) => e.preventDefault()}
          >
            <div className="search-suggestions-header" aria-hidden="true">
              <span>Add a tag filter</span>
              <span>Tests</span>
            </div>
            <ul ref={listRef} id={listId} role="listbox" aria-label="Tag suggestions" className="search-suggestions-list">
              {suggestions.map((tag, index) => (
                <li
                  key={tag.name}
                  id={listId + '-' + index}
                  role="option"
                  aria-selected={index === activeIndex}
                  className={'search-suggestion' + (index === activeIndex ? ' active' : '')}
                  onClick={() => selectSuggestion(tag.name)}
                >
                  <span className="search-suggestion-name">#{tag.name}</span>
                  <span className="search-suggestion-count" aria-label={tag.counts.total + ' tests'}>
                    {tag.counts.total}
                  </span>
                </li>
              ))}
            </ul>
            <div className="search-suggestions-footer" aria-hidden="true">
              {activeIndex >= 0
                ? '↑↓ choose · Enter/Tab add tag · Esc close'
                : '↑↓ choose a tag · plain words match names · Esc close'}
            </div>
          </div>
        )}
      </div>

      <div className="search-terms" id={termsId}>
        {terms.length === 0 ? (
          <span>Words match test names. Start with # to match tags.</span>
        ) : (
          <>
            <span className="search-terms-label">{terms.length > 1 ? 'Match all:' : 'Match:'}</span>
            {terms.map((parsed, index) => {
              const term = resolveSearchTerm(parsed, (tag) => knownTagNames.includes(tag));
              if (term.kind === 'tag' && term.value === '') {
                return (
                  <span key={index} className="search-term" title="A bare # does not filter tests">
                    <span className="search-term-kind">ignored:</span> #
                  </span>
                );
              }
              if (term.kind === 'name') {
                const display = parsed.raw.startsWith('#') ? parsed.raw.slice(1) : parsed.raw;
                return (
                  <span key={index} className="search-term" title={'Test name or id contains "' + display + '"'}>
                    <span className="search-term-kind">name:</span> {display}
                  </span>
                );
              }
              return (
                <span key={index} className="search-term search-term-tag" title="Tests with exactly this tag">
                  <span className="search-term-kind">tag:</span> {term.raw}
                </span>
              );
            })}
          </>
        )}
      </div>

      <div className="filter-row">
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
      </div>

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
            {/* Clear is always visible next to the tags, even when no tag is selected */}
            <button
              type="button"
              className="btn btn-ghost btn-sm"
              style={{ padding: '1px 5px', fontSize: 10 }}
              onClick={() => onChange({ ...filters, tags: [] })}
              disabled={filters.tags.length === 0}
              title="Clear selected tags"
            >
              Clear
            </button>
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

        {tags.length > 0 ? (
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
        ) : (
          <div style={{ fontSize: 11, color: 'var(--text-muted)' }}>No tags yet.</div>
        )}
      </div>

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
                closeSuggestions();
                setSearchDraft('');
                onChange({
                  ...filters,
                  q: '',
                  status: 'all',
                  asVersion: 'all',
                  tags: [],
                });
              }}
            >
              Reset
            </button>
          )}
        </span>
      </div>
    </div>
  );
};

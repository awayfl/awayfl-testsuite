import React, { useCallback, useEffect, useRef, useState } from 'react';
import { Selection } from './types';

export const NARROW_MEDIA_QUERY = '(max-width: 900px)';
const CLOSE_FALLBACK_MS = 320;

export function useDetailTransition(selection: Selection) {
  const [isNarrow, setIsNarrow] = useState<boolean>(() =>
    typeof window !== 'undefined' && typeof window.matchMedia === 'function'
      ? window.matchMedia(NARROW_MEDIA_QUERY).matches
      : false,
  );
  const [renderedSelection, setRenderedSelection] = useState<Selection>(selection);
  const closeTimerRef = useRef<number | null>(null);
  const paneRef = useRef<HTMLElement | null>(null);

  useEffect(() => {
    if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return;
    const mq = window.matchMedia(NARROW_MEDIA_QUERY);
    const onChange = (e: MediaQueryListEvent) => setIsNarrow(e.matches);
    setIsNarrow(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  const clearTimer = useCallback(() => {
    if (closeTimerRef.current !== null) {
      window.clearTimeout(closeTimerRef.current);
      closeTimerRef.current = null;
    }
  }, []);

  useEffect(() => {
    clearTimer();
    if (selection) {
      setRenderedSelection(selection);
      if (paneRef.current) paneRef.current.scrollTop = 0;
      return;
    }

    if (!isNarrow) {
      setRenderedSelection(null);
      return;
    }

    const reducedMotion =
      typeof window !== 'undefined' &&
      typeof window.matchMedia === 'function' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    if (reducedMotion) {
      setRenderedSelection(null);
      return;
    }

    // Keep the last rendered detail mounted while the slide-out animation plays.
    closeTimerRef.current = window.setTimeout(() => {
      closeTimerRef.current = null;
      setRenderedSelection(null);
    }, CLOSE_FALLBACK_MS);

    return clearTimer;
  }, [selection, isNarrow, clearTimer]);

  const onPaneTransitionEnd = useCallback(
    (e: React.TransitionEvent<HTMLElement>) => {
      if (e.target !== e.currentTarget || e.propertyName !== 'transform') return;
      if (!selection) {
        clearTimer();
        setRenderedSelection(null);
      }
    },
    [selection, clearTimer],
  );

  return {
    isNarrow,
    detailOpen: Boolean(selection),
    renderedSelection,
    paneRef,
    onPaneTransitionEnd,
  };
}

"use client";
import { useEffect, useState } from "react";
import { onSnapshot, type DocumentReference, type DocumentSnapshot } from "firebase/firestore";

export interface FirestoreDocResult<T> {
  data: T | null;
  exists: boolean;
  loading: boolean;
  error: Error | null;
}

/**
 * Subscribes to one Firestore document in real time. `ref` must be memoized by
 * the caller (useMemo), as with useFirestoreQuery. A missing document gives
 * `exists: false` without calling `map`.
 */
export function useFirestoreDoc<T>(
  ref: DocumentReference | null,
  map: (snap: DocumentSnapshot) => T,
): FirestoreDocResult<T> {
  const [state, setState] = useState<FirestoreDocResult<T>>({
    data: null,
    exists: false,
    loading: ref !== null,
    error: null,
  });

  useEffect(() => {
    if (!ref) {
      // Same reasoning as useFirestoreQuery: resetting when there is nothing to
      // subscribe to is the intended shape of a hook syncing an external store.
      // eslint-disable-next-line react-hooks/set-state-in-effect
      setState({ data: null, exists: false, loading: false, error: null });
      return;
    }
    setState((s) => ({ ...s, loading: true }));
    return onSnapshot(
      ref,
      (snap) => {
        setState(
          snap.exists()
            ? { data: map(snap), exists: true, loading: false, error: null }
            : { data: null, exists: false, loading: false, error: null },
        );
      },
      (error) => setState({ data: null, exists: false, loading: false, error }),
    );
    // Keyed on the reference, per the contract above.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ref]);

  return state;
}

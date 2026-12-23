"use client";
import { useEffect, useState } from "react";
import {
  onSnapshot,
  type Query,
  type DocumentData,
  type QueryDocumentSnapshot,
} from "firebase/firestore";

export interface FirestoreQueryResult<T> {
  data: T[];
  loading: boolean;
  error: Error | null;
}

/**
 * Subscribes to a Firestore query in real time. `query` must be memoized by
 * the caller (useMemo) — a new query object on every render resubscribes on
 * every render.
 */
export function useFirestoreQuery<T>(
  query: Query<DocumentData> | null,
  mapDoc: (doc: QueryDocumentSnapshot<DocumentData>) => T,
): FirestoreQueryResult<T> {
  const [state, setState] = useState<FirestoreQueryResult<T>>({
    data: [],
    loading: query !== null,
    error: null,
  });

  useEffect(() => {
    if (!query) {
      // Resetting to the empty state when there's nothing to subscribe to (as
      // opposed to a callback fired by an external subscription) is the
      // intentional shape of this effect for a hook that syncs with an
      // external store (Firestore); it does not cause cascading renders since
      // `query` (the only effect dependency) is null on both this render and
      // the next.
      // eslint-disable-next-line react-hooks/set-state-in-effect
      setState({ data: [], loading: false, error: null });
      return;
    }
    setState((s) => ({ ...s, loading: true }));
    const unsubscribe = onSnapshot(
      query,
      (snapshot) => {
        setState({ data: snapshot.docs.map(mapDoc), loading: false, error: null });
      },
      (error) => {
        setState({ data: [], loading: false, error });
      },
    );
    return unsubscribe;
    // mapDoc is expected to be referentially stable enough per render cycle;
    // resubscribing is keyed on the query itself, per the contract above.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [query]);

  return state;
}

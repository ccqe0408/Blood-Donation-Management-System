import { describe, it, expect, vi } from "vitest";
import { renderHook } from "@testing-library/react";
import { onSnapshot } from "firebase/firestore";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";

vi.mock("firebase/firestore", () => ({
  onSnapshot: vi.fn(),
}));

describe("useFirestoreQuery", () => {
  it("maps snapshot docs through mapDoc", () => {
    const unsubscribe = vi.fn();
    const mockDocs = [{ data: () => ({ value: 1 }) }, { data: () => ({ value: 2 }) }];
    vi.mocked(onSnapshot).mockImplementation((_query: unknown, onNext: unknown) => {
      (onNext as (snap: { docs: typeof mockDocs }) => void)({ docs: mockDocs });
      return unsubscribe;
    });

    const mapDoc = (doc: { data: () => { value: number } }) => doc.data().value;
    // Query must stay referentially stable across re-renders (this is the caller's
    // useMemo contract) — hoisted here so the render callback doesn't construct a
    // fresh object every render, which would resubscribe in a tight synchronous loop
    // against this mock's synchronous onNext.
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const query = {} as any;
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const { result, unmount } = renderHook(() => useFirestoreQuery(query, mapDoc as any));

    expect(result.current.data).toEqual([1, 2]);
    expect(result.current.loading).toBe(false);
    expect(result.current.error).toBeNull();

    unmount();
    expect(unsubscribe).toHaveBeenCalledOnce();
  });

  it("returns empty, not-loading state when query is null", () => {
    const { result } = renderHook(() => useFirestoreQuery(null, (d: unknown) => d));
    expect(result.current).toEqual({ data: [], loading: false, error: null });
  });

  it("surfaces the error callback", () => {
    const testError = new Error("permission-denied");
    vi.mocked(onSnapshot).mockImplementation((_query: unknown, _onNext: unknown, onError: unknown) => {
      (onError as (e: Error) => void)(testError);
      return vi.fn();
    });
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const query = {} as any;
    const { result } = renderHook(() => useFirestoreQuery(query, (d: unknown) => d));
    expect(result.current.error).toBe(testError);
    expect(result.current.loading).toBe(false);
  });
});

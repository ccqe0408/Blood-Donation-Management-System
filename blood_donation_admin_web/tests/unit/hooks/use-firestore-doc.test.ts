import { describe, it, expect, vi } from "vitest";
import { renderHook } from "@testing-library/react";
import { onSnapshot } from "firebase/firestore";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";

vi.mock("firebase/firestore", () => ({ onSnapshot: vi.fn() }));

describe("useFirestoreDoc", () => {
  it("maps an existing document", () => {
    const unsubscribe = vi.fn();
    vi.mocked(onSnapshot).mockImplementation((_ref: unknown, onNext: unknown) => {
      (onNext as (snap: unknown) => void)({ id: "e1", exists: () => true, data: () => ({ name: "Drive" }) });
      return unsubscribe;
    });
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const ref = {} as any;
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const map = (snap: any) => snap.data().name as string;

    const { result, unmount } = renderHook(() => useFirestoreDoc(ref, map));

    expect(result.current).toEqual({ data: "Drive", exists: true, loading: false, error: null });
    unmount();
    expect(unsubscribe).toHaveBeenCalledOnce();
  });

  it("reports a missing document without mapping it", () => {
    vi.mocked(onSnapshot).mockImplementation((_ref: unknown, onNext: unknown) => {
      (onNext as (snap: unknown) => void)({ id: "nope", exists: () => false, data: () => undefined });
      return vi.fn();
    });
    const map = vi.fn();
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const ref = {} as any;

    const { result } = renderHook(() => useFirestoreDoc(ref, map));

    expect(result.current).toEqual({ data: null, exists: false, loading: false, error: null });
    expect(map).not.toHaveBeenCalled();
  });

  it("is idle when there is no document to watch", () => {
    const { result } = renderHook(() => useFirestoreDoc(null, (s: unknown) => s));
    expect(result.current).toEqual({ data: null, exists: false, loading: false, error: null });
  });
});

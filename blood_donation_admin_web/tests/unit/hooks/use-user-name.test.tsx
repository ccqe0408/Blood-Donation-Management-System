import { describe, it, expect, vi } from "vitest";
import { renderHook, waitFor } from "@testing-library/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { getDoc } from "firebase/firestore";
import { useUserName } from "@/lib/hooks/use-user-name";

vi.mock("firebase/firestore", () => ({
  doc: vi.fn(),
  getDoc: vi.fn(),
}));

// The real client.ts calls getAuth()/getFirestore() against env-derived config,
// which throws (auth/invalid-api-key) when no Firebase env vars are set, as in
// this test environment. Mocked here per the existing convention in
// tests/unit/auth/sign-in.test.ts — this doesn't touch what's being asserted.
vi.mock("@/lib/firebase/client", () => ({
  firestore: {},
}));

function Wrapper({ children }: { children: React.ReactNode }) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}

describe("useUserName", () => {
  it("resolves the donor's fullName", async () => {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    vi.mocked(getDoc).mockResolvedValue({ data: () => ({ fullName: "Jane Tan" }) } as any);
    const { result } = renderHook(() => useUserName("user-1"), { wrapper: Wrapper });
    await waitFor(() => expect(result.current.data).toBe("Jane Tan"));
  });

  it("falls back to an em dash when the doc has no fullName", async () => {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    vi.mocked(getDoc).mockResolvedValue({ data: () => undefined } as any);
    const { result } = renderHook(() => useUserName("user-2"), { wrapper: Wrapper });
    await waitFor(() => expect(result.current.data).toBe("—"));
  });
});

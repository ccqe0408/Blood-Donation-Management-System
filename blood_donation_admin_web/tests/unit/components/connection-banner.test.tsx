import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { act, render, screen } from "@testing-library/react";
import { onSnapshot } from "firebase/firestore";
import { ConnectionBanner } from "@/components/nav/connection-banner";

vi.mock("@/lib/firebase/client", () => ({ firestore: {} }));
vi.mock("firebase/firestore");

/** The banner's snapshot listener, to feed it answers from the server or the cache. */
function listener() {
  const call = vi.mocked(onSnapshot).mock.calls.at(-1)!;
  return call[2] as unknown as (snap: { metadata: { fromCache: boolean } }) => void;
}

describe("ConnectionBanner", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.mocked(onSnapshot).mockReturnValue(() => {});
  });
  afterEach(() => vi.useRealTimers());

  it("shows only once answers keep coming from the cache, and goes when the server is back", () => {
    render(<ConnectionBanner />);
    act(() => listener()({ metadata: { fromCache: true } }));
    expect(screen.queryByRole("status")).not.toBeInTheDocument();

    act(() => { vi.advanceTimersByTime(3000); });
    expect(screen.getByRole("status")).toHaveTextContent("Offline.");

    act(() => listener()({ metadata: { fromCache: false } }));
    expect(screen.queryByRole("status")).not.toBeInTheDocument();
  });

  it("shows at once when the browser goes offline, and goes after a short blip", () => {
    render(<ConnectionBanner />);
    act(() => { window.dispatchEvent(new Event("offline")); });
    expect(screen.getByRole("status")).toBeInTheDocument();
    act(() => { window.dispatchEvent(new Event("online")); });
    expect(screen.queryByRole("status")).not.toBeInTheDocument();
  });

  it("stays while Firestore is still answering from the cache after the browser is back", () => {
    render(<ConnectionBanner />);
    act(() => listener()({ metadata: { fromCache: true } }));
    act(() => { window.dispatchEvent(new Event("offline")); });
    act(() => { window.dispatchEvent(new Event("online")); });
    expect(screen.getByRole("status")).toBeInTheDocument();
  });
});

import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { EventDetailClient } from "@/components/events/event-detail-client";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "a1", role: "admin" }) }));
vi.mock("next/navigation", () => ({ useRouter: () => ({ push: vi.fn() }), useSearchParams: () => new URLSearchParams() }));

describe("EventDetailClient", () => {
  it("says the event was not found for an unknown id", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: null, exists: false, loading: false, error: null });
    render(<EventDetailClient id="nope" />);
    expect(screen.getByText("Event not found")).toBeInTheDocument();
  });

  it("says the event was not found when the link has no id", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: null, exists: false, loading: false, error: null });
    render(<EventDetailClient id={null} />);
    expect(screen.getByText("Event not found")).toBeInTheDocument();
  });
});

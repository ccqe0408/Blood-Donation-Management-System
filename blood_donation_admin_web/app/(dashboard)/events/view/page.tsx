import { Suspense } from "react";
import { EventDetailClientFromUrl } from "@/components/events/event-detail-client";

// The id comes from ?id= rather than a [id] folder: this is a static export, so
// it cannot pre-build a page for ids that only exist in Firestore at runtime.
export default function Page() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <EventDetailClientFromUrl />
    </Suspense>
  );
}

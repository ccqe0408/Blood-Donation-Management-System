import { Suspense } from "react";
import { AppealCreateClientFromUrl } from "@/components/emergency/appeal-create-client";

// The blood type may come from ?bloodType= (the dashboard's low-stock alerts link here).
export default function Page() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <AppealCreateClientFromUrl />
    </Suspense>
  );
}

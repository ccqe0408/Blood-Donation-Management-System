import { Suspense } from "react";
import { AppealEditClientFromUrl } from "@/components/emergency/appeal-edit-client";

// The id comes from ?id= (see emergency/view/page.tsx for why).
export default function Page() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <AppealEditClientFromUrl />
    </Suspense>
  );
}

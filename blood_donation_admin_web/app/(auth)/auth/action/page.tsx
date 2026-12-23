import { Suspense } from "react";
import { AuthActionClient } from "@/components/auth/auth-action-client";

// Firebase's account emails (reset password, verify email) link here with
// ?mode=&oobCode=, so the page reads them at runtime in the static export.
export default function Page() {
  return (
    <Suspense fallback={null}>
      <AuthActionClient />
    </Suspense>
  );
}

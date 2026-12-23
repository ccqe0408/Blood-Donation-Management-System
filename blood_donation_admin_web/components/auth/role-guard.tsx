"use client";
import { useRouter } from "next/navigation";
import { useEffect, type ReactNode } from "react";
import { useAuth } from "@/lib/auth/session";
import type { AdminRole } from "@/lib/models/admin";

export function RoleGuard({ allow, children }: { allow?: AdminRole[]; children: ReactNode }) {
  const auth = useAuth();
  const router = useRouter();

  useEffect(() => {
    if (auth.status === "unauthenticated") router.replace("/login");
    else if (auth.status === "authenticated" && allow && !allow.includes(auth.admin.role))
      router.replace("/");
  }, [auth, allow, router]);

  if (auth.status !== "authenticated") {
    return <div className="min-h-screen grid place-items-center text-muted-foreground">…</div>;
  }
  if (allow && !allow.includes(auth.admin.role)) {
    return <div className="min-h-screen grid place-items-center text-muted-foreground">…</div>;
  }
  return <>{children}</>;
}

"use client";
import { useEffect, useState, type ReactNode } from "react";
import { onAuthStateChanged, signOut } from "firebase/auth";
import { doc, getDoc, onSnapshot } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { AdminSchema, canUseConsole, type Admin } from "@/lib/models/admin";
import { AuthContext, type AuthState } from "@/lib/auth/session";
import { syncOwnEmail } from "@/lib/data/my-account";

export function AuthProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<AuthState>({ status: "loading" });

  useEffect(() => {
    const unsub = onAuthStateChanged(firebaseAuth, async (user) => {
      if (!user) { setState({ status: "unauthenticated" }); return; }
      try {
        const snap = await getDoc(doc(firestore, "admins", user.uid));
        if (!snap.exists()) { await signOut(firebaseAuth); setState({ status: "unauthenticated" }); return; }
        const raw = snap.data() as Record<string, unknown>;
        const admin: Admin = AdminSchema.parse({
          id: snap.id,
          fullName: raw.fullName,
          email: raw.email,
          role: raw.role,
          createdBy: raw.createdBy,
          active: raw.active ?? true,
          createdAt: (raw.createdAt as { toDate(): Date } | undefined)?.toDate() ?? new Date(),
        });
        if (!admin.active || !canUseConsole(admin.role)) { await signOut(firebaseAuth); setState({ status: "unauthenticated" }); return; }
        // After a new email was confirmed by its link, the account record follows it.
        if (user.email && user.email.toLowerCase() !== admin.email.toLowerCase()) {
          try {
            await syncOwnEmail(admin, user.email);
            admin.email = user.email;
          } catch { /* the record keeps the old address until the next sign-in */ }
        }
        setState({ status: "authenticated", admin });
      } catch {
        await signOut(firebaseAuth);
        setState({ status: "unauthenticated" });
      }
    });
    return () => unsub();
  }, []);

  // A change to the signed-in admin's own record (a new name, a role changed by
  // a super admin, the account switched off) shows straight away.
  const adminId = state.status === "authenticated" ? state.admin.id : null;
  useEffect(() => {
    if (!adminId) return;
    return onSnapshot(doc(firestore, "admins", adminId), (snap) => {
      const raw = snap.data();
      if (!raw || raw.active === false || !canUseConsole(raw.role ?? "admin")) { signOut(firebaseAuth); return; }
      setState((prev) => prev.status !== "authenticated" ? prev : {
        status: "authenticated",
        admin: { ...prev.admin, fullName: raw.fullName ?? prev.admin.fullName, email: raw.email ?? prev.admin.email, role: raw.role ?? prev.admin.role },
      });
    }, () => {});
  }, [adminId]);

  return <AuthContext.Provider value={state}>{children}</AuthContext.Provider>;
}

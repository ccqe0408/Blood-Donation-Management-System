"use client";
import { useContext, createContext } from "react";
import type { Admin } from "@/lib/models/admin";

export type AuthState =
  | { status: "loading" }
  | { status: "unauthenticated" }
  | { status: "authenticated"; admin: Admin };

export const AuthContext = createContext<AuthState | null>(null);

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext);
  if (ctx === null) throw new Error("useAuth must be used inside AuthProvider");
  return ctx;
}

export function useRequireAdmin(): Admin {
  const ctx = useContext(AuthContext);
  if (ctx === null) throw new Error("useRequireAdmin must be used inside AuthProvider");
  if (ctx.status !== "authenticated") {
    throw new Error("useRequireAdmin called outside an authenticated tree");
  }
  return ctx.admin;
}

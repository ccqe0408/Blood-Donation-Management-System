"use client";
import { useQuery } from "@tanstack/react-query";
import { doc, getDoc } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";

export function useUserName(userId: string) {
  return useQuery({
    queryKey: ["user-name", userId],
    queryFn: async () => {
      const snap = await getDoc(doc(firestore, "users", userId));
      return (snap.data()?.fullName as string | undefined) ?? "—";
    },
    enabled: userId.length > 0,
    staleTime: Infinity,
  });
}

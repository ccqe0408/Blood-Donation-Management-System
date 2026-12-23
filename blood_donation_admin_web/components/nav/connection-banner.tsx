"use client";
import { useEffect, useState } from "react";
import { collection, limit, onSnapshot, query, where } from "firebase/firestore";
import { WifiOff } from "lucide-react";
import { firestore } from "@/lib/firebase/client";

/** The first answer often comes from the cache even when online; only a cache answer that lasts this long counts as offline. */
const GRACE_MS = 3000;

/**
 * A strip across the top while the console cannot reach the server, as in the
 * admin app (connection_banner.dart), so staff know the figures may be out of
 * date and that a change will not save until the connection is back.
 * Firestore says so itself: a live query answered from the cache is offline.
 * The browser going offline shows it at once.
 */
export function ConnectionBanner() {
  const [offline, setOffline] = useState(false);

  useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | undefined;
    // Whether Firestore's last answer came from the cache.
    let cached = false;
    const fromCache = (isCached: boolean) => {
      cached = isCached;
      clearTimeout(timer);
      if (!isCached) return setOffline(false);
      timer = setTimeout(() => setOffline(true), GRACE_MS);
    };
    const unsubscribe = onSnapshot(
      query(collection(firestore, "emergencyAppeals"), where("status", "==", "active"), limit(1)),
      { includeMetadataChanges: true },
      (snap) => fromCache(snap.metadata.fromCache),
      () => {},
    );
    const wentOffline = () => { clearTimeout(timer); setOffline(true); };
    // A short blip may come and go before Firestore notices; then no new answer would clear the banner.
    const backOnline = () => { if (!cached) setOffline(false); };
    window.addEventListener("offline", wentOffline);
    window.addEventListener("online", backOnline);
    return () => {
      clearTimeout(timer);
      unsubscribe();
      window.removeEventListener("offline", wentOffline);
      window.removeEventListener("online", backOnline);
    };
  }, []);

  if (!offline) return null;
  return (
    <div role="status" className="sticky top-0 z-40 print:hidden flex items-center gap-2 bg-neutral-800 px-4 py-2 text-sm text-white">
      <WifiOff className="h-4 w-4 shrink-0" aria-hidden />
      Offline. Figures may be out of date, and changes cannot be saved until the connection is back.
    </div>
  );
}

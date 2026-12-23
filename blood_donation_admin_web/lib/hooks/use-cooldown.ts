"use client";
import { useEffect, useState } from "react";

const PREFIX = "cooldown:";

/**
 * A wait between sends of the same email (60 seconds by default), kept for the
 * browser tab so reloading the page does not skip it. `start()` after a send;
 * `left` is the seconds still to wait, 0 when another may be sent.
 */
export function useCooldown(key: string, seconds = 60): { left: number; start: () => void } {
  const storageKey = PREFIX + key;
  // The clock, read each second while mounted (and on a send).
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, []);
  const until = typeof window === "undefined" ? 0 : Number(window.sessionStorage.getItem(storageKey) ?? 0);
  return {
    left: Math.max(0, Math.ceil((until - now) / 1000)),
    start: () => {
      const at = Date.now();
      window.sessionStorage.setItem(storageKey, String(at + seconds * 1000));
      setNow(at);
    },
  };
}

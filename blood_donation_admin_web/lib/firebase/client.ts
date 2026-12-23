import { initializeApp, getApps, type FirebaseApp } from "firebase/app";
import { getAuth, type Auth } from "firebase/auth";
import {
  getFirestore, initializeFirestore, persistentLocalCache, persistentMultipleTabManager, type Firestore,
} from "firebase/firestore";

const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY!,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN!,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID!,
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET!,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID!,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID!,
};

let app: FirebaseApp;
if (typeof window !== "undefined") {
  app = getApps()[0] ?? initializeApp(config);
} else {
  app = getApps()[0] ?? initializeApp(config);
}

export const firebaseApp: FirebaseApp = app;
export const firebaseAuth: Auth = getAuth(app);
/**
 * In the browser, Firestore keeps what it has read in IndexedDB (shared by all
 * open tabs). A page opened from a list or the dashboard then shows the cached
 * copy at once and updates when the server answers, instead of waiting on a
 * round trip first. initializeFirestore throws if it already ran (hot reload),
 * so fall back to the instance that exists.
 */
function createFirestore(): Firestore {
  if (typeof window === "undefined") return getFirestore(app);
  try {
    return initializeFirestore(app, { localCache: persistentLocalCache({ tabManager: persistentMultipleTabManager() }) });
  } catch {
    return getFirestore(app);
  }
}

export const firestore: Firestore = createFirestore();

import { getApp, getApps, initializeApp, type FirebaseApp } from "firebase/app";
import { getAuth, type Auth } from "firebase/auth";
import {
  getFirestore,
  initializeFirestore,
  persistentLocalCache,
  persistentMultipleTabManager,
  type Firestore,
} from "firebase/firestore";

// NEXT_PUBLIC_* variables must be referenced statically so Next can inline them.
const firebaseConfig = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

export const isFirebaseConfigured = Boolean(firebaseConfig.apiKey && firebaseConfig.projectId && firebaseConfig.appId);

export interface PersistenceStatus {
  mode: "persistent" | "memory-fallback";
  error?: string;
}

let _app: FirebaseApp | undefined;
let _auth: Auth | undefined;
let _db: Firestore | undefined;
let _persistenceStatus: PersistenceStatus = { mode: "persistent" };

export function getFirebaseApp(): FirebaseApp {
  if (typeof window === "undefined") throw new Error("Firebase client SDK is browser-only here");
  if (!_app) _app = getApps().length ? getApp() : initializeApp(firebaseConfig);
  return _app;
}

export function getAuthInstance(): Auth {
  if (!_auth) _auth = getAuth(getFirebaseApp());
  return _auth;
}

export function getPersistenceStatus(): PersistenceStatus {
  return _persistenceStatus;
}

/** Firestore with offline persistence (reports fallback explicitly if IndexedDB persistence fails). */
export function getDb(): Firestore {
  if (!_db) {
    const app = getFirebaseApp();
    try {
      _db = initializeFirestore(app, {
        localCache: persistentLocalCache({ tabManager: persistentMultipleTabManager() }),
        ignoreUndefinedProperties: true,
      });
      _persistenceStatus = { mode: "persistent" };
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      _db = getFirestore(app);
      // Ignore HMR re-init error when Firestore was already initialized with persistent cache
      if (!/already been called/i.test(msg)) {
        console.warn("[firebase] Offline persistence unavailable, falling back to memory cache:", msg);
        _persistenceStatus = {
          mode: "memory-fallback",
          error: `অফলাইন পারসিস্টেন্স চালু করা যায়নি (${msg})। ট্যাব বন্ধ করলে অসংরক্ষিত পরিবর্তন হারাতে পারে।`,
        };
      }
    }
  }
  return _db;
}

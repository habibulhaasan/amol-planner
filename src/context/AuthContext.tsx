"use client";
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import {
  GoogleAuthProvider,
  createUserWithEmailAndPassword,
  onAuthStateChanged,
  signInAnonymously,
  signInWithEmailAndPassword,
  signInWithPopup,
  signOut as fbSignOut,
  type User,
} from "firebase/auth";
import { getAuthInstance, isFirebaseConfigured } from "@/lib/firebase";

interface AuthApi {
  user: User | null;
  loading: boolean;
  google: () => Promise<void>;
  emailSignIn: (email: string, pass: string) => Promise<void>;
  emailSignUp: (email: string, pass: string) => Promise<void>;
  guest: () => Promise<void>;
  signOut: () => Promise<void>;
}

const Ctx = createContext<AuthApi | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(isFirebaseConfigured);

  useEffect(() => {
    if (!isFirebaseConfigured) return;
    return onAuthStateChanged(
      getAuthInstance(),
      (u) => {
        setUser(u);
        setLoading(false);
      },
      () => {
        setLoading(false);
      }
    );
  }, []);

  const api = useMemo<AuthApi>(
    () => ({
      user,
      loading,
      google: async () => {
        const cap = (window as unknown as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor;
        if (cap?.isNativePlatform?.()) {
          throw Object.assign(new Error("Native Google sign-in requires Android OAuth setup"), {
            code: "auth/native-google-unsupported",
          });
        }
        await signInWithPopup(getAuthInstance(), new GoogleAuthProvider());
      },
      emailSignIn: async (e, p) => {
        await signInWithEmailAndPassword(getAuthInstance(), e, p);
      },
      emailSignUp: async (e, p) => {
        await createUserWithEmailAndPassword(getAuthInstance(), e, p);
      },
      guest: async () => {
        await signInAnonymously(getAuthInstance());
      },
      signOut: async () => {
        await fbSignOut(getAuthInstance());
      },
    }),
    [user, loading]
  );
  return <Ctx.Provider value={api}>{children}</Ctx.Provider>;
}

export const useAuth = () => {
  const c = useContext(Ctx);
  if (!c) throw new Error("useAuth outside AuthProvider");
  return c;
};

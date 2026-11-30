"use client";
import { AuthProvider, useAuth } from "@/context/AuthContext";
import { PlannerProvider } from "@/context/PlannerContext";
import { UiProvider } from "@/context/UiContext";
import { isFirebaseConfigured } from "@/lib/firebase";
import AppShell from "@/components/layout/AppShell";
import LoginScreen from "@/components/auth/LoginScreen";
import SetupNotice from "@/components/auth/SetupNotice";

function Gate() {
  const { user, loading } = useAuth();
  if (!isFirebaseConfigured) return <SetupNotice />;
  if (loading) return <div className="center-screen"><div className="spin" aria-label="লোড হচ্ছে" /></div>;
  if (!user) return <LoginScreen />;
  return (
    <PlannerProvider uid={user.uid} key={user.uid}>
      <UiProvider>
        <AppShell />
      </UiProvider>
    </PlannerProvider>
  );
}

export default function Page() {
  return (
    <AuthProvider>
      <Gate />
    </AuthProvider>
  );
}

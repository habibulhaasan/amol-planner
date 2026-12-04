"use client";
import { useState } from "react";
import { useAuth } from "@/context/AuthContext";
import Icon from "@/components/common/Icon";

const errText = (code?: string) => {
  switch (code) {
    case "auth/invalid-credential":
    case "auth/wrong-password":
    case "auth/user-not-found":
      return "ইমেইল বা পাসওয়ার্ড ঠিক নয়।";
    case "auth/invalid-email":
      return "ইমেইল ঠিকানাটি সঠিক নয়।";
    case "auth/email-already-in-use":
      return "এই ইমেইল দিয়ে আগে থেকেই অ্যাকাউন্ট আছে।";
    case "auth/weak-password":
      return "পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।";
    case "auth/operation-not-allowed":
    case "auth/admin-restricted-operation":
      return "এই লগইন পদ্ধতি Firebase কনসোলে চালু করা নেই।";
    case "auth/network-request-failed":
      return "ইন্টারনেট সংযোগ নেই।";
    case "auth/native-google-unsupported":
      return "অ্যান্ড্রয়েড অ্যাপে Google লগইন এখনো কনফিগার করা হয়নি। অনুগ্রহ করে ইমেইল/পাসওয়ার্ড বা অতিথি হিসেবে লগইন করুন।";
    case "auth/unauthorized-domain":
      return "এই ডোমেইনটি Firebase Auth-এ অনুমোদিত নয়।";
    case "auth/popup-closed-by-user":
    case "auth/cancelled-popup-request":
      return "";
    default:
      return "লগইন করা যায়নি। আবার চেষ্টা করুন।";
  }
};

export default function LoginScreen() {
  const A = useAuth();
  const [mode, setMode] = useState<"in" | "up">("in");
  const [email, setEmail] = useState("");
  const [pass, setPass] = useState("");
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const isNative = typeof window !== "undefined" && Boolean((window as unknown as { Capacitor?: { isNativePlatform?: () => boolean } }).Capacitor?.isNativePlatform?.());

  const run = async (fn: () => Promise<void>) => {
    setErr("");
    setBusy(true);
    try { await fn(); } catch (e: any) { setErr(errText(e?.code)); } finally { setBusy(false); }
  };

  return (
    <div className="center-screen">
      <form
        className="login"
        onSubmit={(e) => { e.preventDefault(); run(() => (mode === "in" ? A.emailSignIn(email, pass) : A.emailSignUp(email, pass))); }}
      >
        <div className="brand" style={{ marginBottom: 14 }}>
          <span className="logo"><Icon name="moon-star" /></span>
          <div><b>আমল প্ল্যানার</b><small>দৈনিক · মাসিক · ক্যালেন্ডার</small></div>
        </div>
        <button type="button" className="lbtn" disabled={busy} onClick={() => run(A.google)}>Google দিয়ে চালিয়ে যান</button>
        <div className="or"><span>অথবা ইমেইল দিয়ে</span></div>
        <input type="email" required autoComplete={isNative ? "off" : "email"} placeholder="ইমেইল" value={email} onChange={(e) => setEmail(e.target.value)} />
        <input type="password" required minLength={6} autoComplete={isNative ? "off" : (mode === "in" ? "current-password" : "new-password")} placeholder="পাসওয়ার্ড" value={pass} onChange={(e) => setPass(e.target.value)} />
        {err && <div className="lerr" role="alert">{err}</div>}
        <button type="submit" className="lbtn pri" disabled={busy}>{mode === "in" ? "লগইন" : "অ্যাকাউন্ট খুলুন"}</button>
        <button type="button" className="llink" onClick={() => { setMode(mode === "in" ? "up" : "in"); setErr(""); }}>
          {mode === "in" ? "নতুন? অ্যাকাউন্ট খুলুন" : "আগে থেকেই অ্যাকাউন্ট আছে? লগইন"}
        </button>
        <button type="button" className="llink" disabled={busy} onClick={() => run(A.guest)}>অতিথি হিসেবে চালিয়ে যান</button>
      </form>
    </div>
  );
}

"use client";
import { useEffect, useRef, useState } from "react";
import { useAuth } from "@/context/AuthContext";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { COLORS, NAV } from "@/lib/constants";
import { fIso } from "@/lib/utils";
import type { PageKey } from "@/lib/types";
import Icon from "@/components/common/Icon";

const START_PAGES: { value: PageKey | "last"; label: string }[] = [
  ...NAV.filter((n) => n.p !== "s").map((n) => ({ value: n.p, label: n.label })),
  { value: "last", label: "শেষ দেখা পাতা (Last visited)" },
];

export default function SettingsView() {
  const { cfg, updCfg, exportBackupJson, importBackupJson } = usePlanner();
  const ui = useUi();
  const { user, signOut } = useAuth();
  const [notifPerm, setNotifPerm] = useState<string>("unsupported");
  const fileRef = useRef<HTMLInputElement>(null);

  const exportJson = () => {
    const data = exportBackupJson();
    const blob = new Blob([data], { type: "application/json;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `amol-planner-backup-${fIso(new Date())}.json`;
    a.click();
    URL.revokeObjectURL(url);
    ui.msg("JSON ব্যাকআপ ডাউনলোড হয়েছে");
  };

  const importJson = async (file?: File) => {
    if (!file) return;
    try {
      const text = await file.text();
      importBackupJson(text);
      ui.msg("ব্যাকআপ সফলভাবে ইম্পোর্ট হয়েছে");
    } catch {
      ui.msg("সঠিক JSON ব্যাকআপ ফাইল নয়");
    } finally {
      if (fileRef.current) fileRef.current.value = "";
    }
  };

  useEffect(() => {
    if (typeof window !== "undefined" && "Notification" in window) {
      setNotifPerm(Notification.permission);
    }
  }, []);

  const requestWebNotif = async () => {
    if (typeof window === "undefined" || !("Notification" in window)) return;
    try {
      const p = await Notification.requestPermission();
      setNotifPerm(p);
      if (p === "granted") {
        updCfg((d) => { d.ntf = true; });
        ui.msg("ব্রাউজার নোটিফিকেশন চালু হয়েছে");
      } else {
        ui.msg("ব্রাউজার নোটিফিকেশন অনুমতি দেওয়া হয়নি");
      }
    } catch {
      ui.msg("নোটিফিকেশন অনুমতি নেওয়া যায়নি");
    }
  };

  const userName = user?.isAnonymous ? "অতিথি" : user?.displayName || user?.email || "";
  const startPg = cfg.startPg || "d";
  const ntfEnabled = cfg.ntf !== false;

  return (
    <div className="sv">
      <div className="hero">
        <div>
          <small>ওয়েব ও অ্যান্ড্রয়েড</small>
          <h1>সেটিংস</h1>
          <p>লগইনের পর প্রথম পাতা, থিম ও নোটিফিকেশন পছন্দ নির্ধারণ করুন</p>
        </div>
        <span className="sv-ico" aria-hidden="true"><Icon name="settings" /></span>
      </div>

      <div className="sv-grid">
        <section className="cc">
          <header>
            <h3><Icon name="smartphone" />লগইনের পর প্রথম পাতা</h3>
          </header>
          <p className="sv-desc">
            ওয়েব ও অ্যান্ড্রয়েড অ্যাপে লগইন বা অ্যাপ খোলার পর প্রথমে কোন পাতা দেখাবে তা বেছে নিন।
          </p>
          <div className="sv-chips" role="radiogroup" aria-label="প্রাথমিক পাতা">
            {START_PAGES.map((opt) => (
              <button
                key={opt.value}
                type="button"
                role="radio"
                aria-checked={startPg === opt.value}
                className={"ch " + (startPg === opt.value ? "on" : "")}
                onClick={() => {
                  updCfg((d) => { d.startPg = opt.value; });
                  ui.msg(`প্রাথমিক পাতা “${opt.label}” সেট হয়েছে`);
                }}
              >
                {opt.label}
              </button>
            ))}
          </div>
        </section>

        <section className="cc">
          <header>
            <h3><Icon name="bell" />পুশ নোটিফিকেশন (ক্যালেন্ডার কাজ)</h3>
          </header>
          <p className="sv-desc">
            ক্যালেন্ডারের কাজে সময় নির্ধারণ করা থাকলে সেই সময়ে অ্যান্ড্রয়েড অ্যাপে পুশ নোটিফিকেশন পাঠানো হবে।
          </p>
          <label className="sv-toggle">
            <input
              type="checkbox"
              checked={ntfEnabled}
              onChange={(e) => {
                const on = e.target.checked;
                updCfg((d) => { d.ntf = on; });
                ui.msg(on ? "ক্যালেন্ডার নোটিফিকেশন চালু হয়েছে" : "ক্যালেন্ডার নোটিফিকেশন বন্ধ হয়েছে");
              }}
            />
            <span>নির্ধারিত সময়ে রিমাইন্ডার নোটিফিকেশন চালু রাখুন</span>
          </label>
          <div className="sv-row">
            <span className="sv-meta">
              <Icon name="globe" />
              ওয়েব ব্রাউজার অনুমতি:{" "}
              <b>
                {notifPerm === "granted"
                  ? "চালু আছে"
                  : notifPerm === "denied"
                  ? "ব্লক করা"
                  : notifPerm === "default"
                  ? "অনুমতি দেওয়া হয়নি"
                  : "সমর্থিত নয়"}
              </b>
            </span>
            {notifPerm === "default" && (
              <button type="button" className="ib sm" onClick={requestWebNotif}>
                অনুমতি দিন
              </button>
            )}
          </div>
        </section>

        <section className="cc">
          <header>
            <h3><Icon name="palette" />থিম ও ডার্ক মোড</h3>
          </header>
          <div className="sv-row">
            <span>থিমের রঙ</span>
            <div className="palpop-in">
              <span className="sws" role="group" aria-label="রঙ">
                {COLORS.map((c) => (
                  <button
                    key={c}
                    type="button"
                    className={"sw" + (cfg.theme === c ? " on" : "")}
                    style={{ background: c }}
                    title={c === "#222222" ? "Minimal (কালো-ধূসর)" : c}
                    aria-label={"রঙ " + c}
                    onClick={() => ui.setTheme(c)}
                  />
                ))}
              </span>
              <input
                type="color"
                aria-label="নিজের পছন্দের রঙ"
                value={cfg.theme}
                onChange={(e) => ui.setTheme(e.target.value)}
              />
            </div>
          </div>
          <div className="sv-row">
            <span>মোড</span>
            <button type="button" className="ib" onClick={ui.toggleDark} aria-pressed={ui.dark}>
              <Icon name="contrast" /><span>{ui.dark ? "লাইট মোড চালু করুন" : "ডার্ক মোড চালু করুন"}</span>
            </button>
          </div>
        </section>

        <section className="cc">
          <header>
            <h3><Icon name="calendar-cog" />সাধারণ পছন্দ ও অ্যাকাউন্ট</h3>
          </header>
          <div className="sv-row">
            <label htmlFor="sv-ws">সপ্তাহ শুরু</label>
            <select id="sv-ws" className="sv-sel" value={cfg.ws} onChange={(e) => updCfg((d) => { d.ws = +e.target.value; })}>
              <option value="6">শনিবার</option>
              <option value="0">রবিবার</option>
              <option value="1">সোমবার</option>
            </select>
          </div>
          <div className="sv-row">
            <label htmlFor="sv-yg">পুরো বছরের লেআউট</label>
            <select id="sv-yg" className="sv-sel" value={cfg.yg || "3"} onChange={(e) => updCfg((d) => { d.yg = e.target.value as "l" | "3" | "4" | "6"; })}>
              <option value="3">৩ সারি (৪×৩)</option>
              <option value="4">৪ সারি (৩×৪)</option>
              <option value="6">৬ সারি (২×৬)</option>
              <option value="l">লম্বা তালিকা</option>
            </select>
          </div>
          <div className="sv-row">
            <span>ডেটা ব্যাকআপ (JSON)</span>
            <div className="row">
              <button type="button" className="ib sm" onClick={exportJson}>
                <Icon name="download" /><span>এক্সপোর্ট</span>
              </button>
              <button type="button" className="ib sm" onClick={() => fileRef.current?.click()}>
                <Icon name="plus" /><span>ইম্পোর্ট</span>
              </button>
              <input
                ref={fileRef}
                type="file"
                accept=".json,application/json"
                style={{ display: "none" }}
                onChange={(e) => importJson(e.target.files?.[0])}
              />
            </div>
          </div>
          <div className="sv-row sv-acc">
            <span className="sv-uname" title={userName}>{userName || "অ্যাকাউন্ট"}</span>
            <button type="button" className="ib" onClick={() => signOut()}>
              <Icon name="log-out" /><span>লগ আউট</span>
            </button>
          </div>
        </section>
      </div>
    </div>
  );
}

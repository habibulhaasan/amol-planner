"use client";
import { useEffect, useRef, useState } from "react";
import { useAuth } from "@/context/AuthContext";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { COLORS, NAV } from "@/lib/constants";
import Icon from "@/components/common/Icon";

const NAV_KEY = "amol_nav_collapsed";

function ThemeSwatches() {
  const { cfg } = usePlanner();
  const ui = useUi();
  return (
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
        id="cc"
        title="নিজের পছন্দের রঙ"
        aria-label="নিজের পছন্দের রঙ"
        value={cfg.theme}
        onChange={(e) => ui.setTheme(e.target.value)}
      />
    </div>
  );
}

export function Sidebar() {
  const { pg, setPg, dark, toggleDark } = useUi();
  const { cfg } = usePlanner();
  const { user, signOut } = useAuth();
  const [collapsed, setCollapsed] = useState(false);
  const [palOpen, setPalOpen] = useState(false);
  const palRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    try {
      if (localStorage.getItem(NAV_KEY) === "1") setCollapsed(true);
    } catch {}
  }, []);

  useEffect(() => {
    if (!palOpen) return;
    const onDoc = (e: MouseEvent) => {
      if (palRef.current && !palRef.current.contains(e.target as Node)) setPalOpen(false);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setPalOpen(false);
    };
    document.addEventListener("click", onDoc);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("click", onDoc);
      document.removeEventListener("keydown", onKey);
    };
  }, [palOpen]);

  const toggle = () => {
    setCollapsed((prev) => {
      const next = !prev;
      try { localStorage.setItem(NAV_KEY, next ? "1" : "0"); } catch {}
      requestAnimationFrame(() => window.dispatchEvent(new Event("resize")));
      return next;
    });
  };

  const userName = user?.isAnonymous ? "অতিথি" : user?.displayName || user?.email || "";

  return (
    <aside className={"side" + (collapsed ? " col" : "")}>
      <div className="side-top">
        <div className="brand">
          <span className="logo"><Icon name="moon-star" /></span>
          {!collapsed && (
            <div className="brand-txt">
              <b>আমল প্ল্যানার</b>
              <small>দৈনিক · মাসিক · ক্যালেন্ডার</small>
            </div>
          )}
        </div>
        <button
          type="button"
          className="ib sm side-tog"
          aria-expanded={!collapsed}
          aria-controls="side-nav"
          aria-label={collapsed ? "নেভিগেশন বড় করুন" : "নেভিগেশন ছোট করুন"}
          title={collapsed ? "নেভিগেশন বড় করুন" : "নেভিগেশন ছোট করুন"}
          onClick={toggle}
        >
          <Icon name={collapsed ? "panel-left-open" : "panel-left-close"} />
        </button>
      </div>
      <nav id="side-nav" className="nav" aria-label="পাতা">
        {NAV.map((n) => (
          <button
            key={n.p}
            className={"nv" + (pg === n.p ? " on" : "")}
            type="button"
            title={n.label}
            aria-label={n.label}
            aria-current={pg === n.p ? "page" : undefined}
            onClick={() => setPg(n.p)}
          >
            <Icon name={n.icon} />
            {!collapsed && <span>{n.label}</span>}
          </button>
        ))}
      </nav>
      <div className="side-foot">
        <div className="side-pal" ref={palRef}>
          <button
            type="button"
            className={"nv" + (palOpen ? " actv" : "")}
            title="রঙ বদলান"
            aria-label="রঙ বদলান"
            aria-expanded={palOpen}
            onClick={() => setPalOpen((v) => !v)}
          >
            <Icon name="palette" />
            {!collapsed && <span>রঙ বদলান</span>}
            {!collapsed && <span className="cdot" style={{ background: cfg.theme }} aria-hidden="true" />}
          </button>
          <div
            className={"side-palpop" + (palOpen ? " open" : "")}
            role="region"
            aria-label="থিম রঙ"
            aria-hidden={!palOpen}
            inert={!palOpen ? true : undefined}
          >
            <div className="side-palpop-in">
              <div className="palpop-card">
                <ThemeSwatches />
              </div>
            </div>
          </div>
        </div>
        <button
          type="button"
          className="nv"
          title={dark ? "লাইট মোড" : "ডার্ক মোড"}
          aria-label={dark ? "লাইট মোড" : "ডার্ক মোড"}
          aria-pressed={dark}
          onClick={toggleDark}
        >
          <Icon name="contrast" />
          {!collapsed && <span>{dark ? "লাইট মোড" : "ডার্ক মোড"}</span>}
        </button>
        <div className="userrow">
          <div className="userbox" title={userName}>
            {collapsed ? (userName.trim().charAt(0).toUpperCase() || "অ") : userName}
          </div>
          <button
            type="button"
            className="ib sm logout-ic"
            title="লগ আউট"
            aria-label="লগ আউট"
            onClick={() => signOut()}
          >
            <Icon name="log-out" />
          </button>
        </div>
      </div>
    </aside>
  );
}

export function BottomNav() {
  const { pg, setPg } = useUi();
  const [collapsed, setCollapsed] = useState(false);

  useEffect(() => {
    document.body.classList.toggle("bnav-col", collapsed);
    return () => { document.body.classList.remove("bnav-col"); };
  }, [collapsed]);

  return (
    <div className={"bnav-wrap" + (collapsed ? " col" : "")}>
      <button
        type="button"
        className="bnav-tog"
        aria-expanded={!collapsed}
        aria-controls="bottom-nav"
        aria-label={collapsed ? "নেভিগেশন দেখান" : "নেভিগেশন লুকান"}
        title={collapsed ? "নেভিগেশন দেখান" : "নেভিগেশন লুকান"}
        onClick={() => setCollapsed((v) => !v)}
      >
        <Icon name={collapsed ? "chevron-up" : "chevron-down"} />
      </button>
      <nav id="bottom-nav" className="bnav" aria-label="পাতা">
        {NAV.map((n) => (
          <button
            key={n.p}
            className={"nv" + (pg === n.p ? " on" : "")}
            type="button"
            aria-label={n.label}
            aria-current={pg === n.p ? "page" : undefined}
            onClick={() => setPg(n.p)}
          >
            <Icon name={n.icon} /><span>{n.short}</span>
          </button>
        ))}
      </nav>
    </div>
  );
}

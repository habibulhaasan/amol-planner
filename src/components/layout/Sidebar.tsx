"use client";
import { useEffect, useState } from "react";
import { useAuth } from "@/context/AuthContext";
import { useUi } from "@/context/UiContext";
import { NAV } from "@/lib/constants";
import Icon from "@/components/common/Icon";

const NAV_KEY = "amol_nav_collapsed";

export function Sidebar() {
  const { pg, setPg } = useUi();
  const { user } = useAuth();
  const [collapsed, setCollapsed] = useState(false);

  useEffect(() => {
    try {
      if (localStorage.getItem(NAV_KEY) === "1") setCollapsed(true);
    } catch {}
  }, []);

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
      <div className="userbox" title={userName}>
        {collapsed ? (userName.trim().charAt(0).toUpperCase() || "অ") : userName}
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

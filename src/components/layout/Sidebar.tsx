"use client";
import { useAuth } from "@/context/AuthContext";
import { useUi } from "@/context/UiContext";
import { NAV } from "@/lib/constants";
import Icon from "@/components/common/Icon";

export function Sidebar() {
  const { pg, setPg } = useUi();
  const { user } = useAuth();
  return (
    <aside className="side">
      <div className="brand">
        <span className="logo"><Icon name="moon-star" /></span>
        <div><b>আমল প্ল্যানার</b><small>দৈনিক · মাসিক · ক্যালেন্ডার</small></div>
      </div>
      <nav className="nav" aria-label="পাতা">
        {NAV.map((n) => (
          <button key={n.p} className={"nv" + (pg === n.p ? " on" : "")} type="button" onClick={() => setPg(n.p)}>
            <Icon name={n.icon} /><span>{n.label}</span>
          </button>
        ))}
      </nav>
      <div className="userbox" title={user?.email || ""}>
        {user?.isAnonymous ? "অতিথি" : user?.displayName || user?.email}
      </div>
    </aside>
  );
}

export function BottomNav() {
  const { pg, setPg } = useUi();
  return (
    <nav className="bnav" aria-label="পাতা">
      {NAV.map((n) => (
        <button key={n.p} className={"nv" + (pg === n.p ? " on" : "")} type="button" onClick={() => setPg(n.p)}>
          <Icon name={n.icon} /><span>{n.short}</span>
        </button>
      ))}
    </nav>
  );
}

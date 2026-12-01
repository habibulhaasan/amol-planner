"use client";
import { useEffect, useRef } from "react";
import { useAuth } from "@/context/AuthContext";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { COLORS, MB } from "@/lib/constants";
import Icon from "@/components/common/Icon";
import { useMultiDate } from "@/hooks/useMultiDate";

export default function TopBar() {
  const { cfg, updCfg } = usePlanner();
  const ui = useUi();
  const { signOut } = useAuth();
  const { pg, view, M, Y } = ui;
  const hide = pg === "i" || pg === "d";
  const pal = useRef<HTMLDetailsElement>(null);
  const md = useMultiDate();
  const grid = view === "y" && (cfg.yg || "3") !== "l";

  useEffect(() => {
    const h = (e: MouseEvent) => {
      const d = pal.current;
      if (d && d.open && !d.contains(e.target as Node)) d.open = false;
    };
    document.addEventListener("click", h);
    return () => document.removeEventListener("click", h);
  }, []);

  return (
    <header className="top">
      <div className="mbrand"><span className="logo"><Icon name="moon-star" /></span>আমল প্ল্যানার</div>
      <div className="ctx" style={{ display: hide ? "none" : "" }}>
        <button className="ib" type="button" aria-label="আগের মাস" onClick={() => ui.nav(-1)}><Icon name="chevron-left" /></button>
        <select aria-label="মাস" value={M} onChange={(e) => { ui.closePopup(); ui.setM(+e.target.value); }}>
          {MB.map((m, i) => <option key={i} value={i}>{m}</option>)}
        </select>
        <button className="ib" type="button" aria-label="পরের মাস" onClick={() => ui.nav(1)}><Icon name="chevron-right" /></button>
        <select aria-label="বছর" value={Y} onChange={(e) => ui.setY(+e.target.value)}>
          {ui.years.map((y) => <option key={y} value={y}>{y}</option>)}
        </select>
        <select aria-label="সপ্তাহ শুরু" value={cfg.ws} style={{ display: pg === "h" ? "none" : "" }} onChange={(e) => updCfg((d) => { d.ws = +e.target.value; })}>
          <option value="6">শনিবার থেকে শুরু</option>
          <option value="0">রবিবার থেকে শুরু</option>
          <option value="1">সোমবার থেকে শুরু</option>
        </select>
        <button className="ib lb" type="button" onClick={() => ui.setView(view === "y" ? "m" : "y")}>
          {view === "y" ? <><Icon name="file" />এক মাস</> : <><Icon name="calendar-range" />পুরো বছর</>}
        </button>
        <select id="yg" aria-label="বছরের লেআউট" value={cfg.yg || "3"} style={{ display: view === "y" ? "" : "none" }} onChange={(e) => updCfg((d) => { d.yg = e.target.value as "l" | "3" | "4"; })}>
          <option value="3">৩ সারি (৪×৩)</option>
          <option value="4">৪ সারি (৩×৪)</option>
          <option value="l">লম্বা তালিকা</option>
        </select>
        <select id="zy" aria-label="বছরের জুম" style={{ display: grid ? "" : "none" }} value={cfg.yz || "w"} onChange={(e) => updCfg((d) => { d.yz = e.target.value; })}>
          <option value="w">জুম: প্রস্থে ফিট</option>
          <option value="s">জুম: পুরো স্ক্রিনে ফিট</option>
          <option value="0.3">৩০%</option>
          <option value="0.4">৪০%</option>
          <option value="0.5">৫০%</option>
          <option value="0.75">৭৫%</option>
          <option value="1">১০০%</option>
        </select>
        <button className="ib lb" type="button" style={{ display: grid ? "" : "none" }} title="প্রস্থে ফিট করুন" onClick={() => { updCfg((d) => { d.yz = "w"; }); window.scrollTo(0, 0); }}>
          <Icon name="contrast" />ফিট
        </button>
        <button className={"ib lb" + (ui.MD.on ? " pri" : "")} type="button" style={{ display: pg === "c" || pg === "b" ? "" : "none" }} onClick={md.toggleMode}>
          <Icon name="calendar-plus" />বহু তারিখে কাজ
        </button>
        <select id="zm" aria-label="জুম" style={{ display: grid ? "none" : "" }} value={cfg.zoom || "a"} onChange={(e) => updCfg((d) => { d.zoom = e.target.value; })}>
          <option value="a">জুম: অটো</option>
          <option value="0.5">৫০%</option>
          <option value="0.75">৭৫%</option>
          <option value="1">১০০%</option>
          <option value="1.25">১২৫%</option>
        </select>
      </div>
      <div className="act">
        <button id="pm" className="ib pri" type="button" aria-haspopup="dialog" style={{ display: hide ? "none" : "" }} onClick={(e) => ui.togglePopup("pdf", e.currentTarget)}>
          <Icon name="download" /><span className="lbl">PDF</span><Icon name="chevron-down" />
        </button>
        <button id="pb" className="ib" type="button" aria-label="Print" style={{ display: hide ? "none" : "" }} onClick={() => window.print()}>
          <Icon name="printer" />
        </button>
        <details className="pal" ref={pal}>
          <summary className="ib" aria-label="রঙ বদলান"><Icon name="palette" /></summary>
          <div className="palpop">
            <span className="sws" role="group" aria-label="রঙ">
              {COLORS.map((c) => (
                <button
                  key={c} type="button" className={"sw" + (cfg.theme === c ? " on" : "")} style={{ background: c }}
                  title={c === "#222222" ? "Minimal (কালো-ধূসর)" : c} aria-label={"রঙ " + c} onClick={() => ui.setTheme(c)}
                />
              ))}
            </span>
            <input type="color" id="cc" title="নিজের পছন্দের রঙ" aria-label="নিজের পছন্দের রঙ" value={cfg.theme} onChange={(e) => ui.setTheme(e.target.value)} />
          </div>
        </details>
        <button className="ib" type="button" aria-label="ডার্ক মোড" onClick={ui.toggleDark}><Icon name="contrast" /></button>
        <button className="ib" type="button" aria-label="লগ আউট" title="লগ আউট" onClick={() => signOut()}><Icon name="log-out" /></button>
      </div>
    </header>
  );
}

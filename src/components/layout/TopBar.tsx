"use client";
import { useEffect, useRef, useState } from "react";
import { useAuth } from "@/context/AuthContext";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { COLORS, MB } from "@/lib/constants";
import { GRID_ZOOM_STEPS, stepGridZoom } from "@/lib/fit";
import Icon from "@/components/common/Icon";
import { useMultiDate } from "@/hooks/useMultiDate";

export default function TopBar() {
  const { cfg, updCfg } = usePlanner();
  const ui = useUi();
  const { signOut } = useAuth();
  const { pg, view, M, Y } = ui;
  const hide = pg === "i" || pg === "d" || pg === "t";
  const pal = useRef<HTMLDetailsElement>(null);
  const md = useMultiDate();
  const [optsOpen, setOptsOpen] = useState(false);
  const grid = view === "y" && (cfg.yg || "3") !== "l";
  const yz = cfg.yz || "w";
  const isCustomYz = yz !== "w" && yz !== "s" && !GRID_ZOOM_STEPS.some((z) => String(z) === yz);

  useEffect(() => {
    const h = (e: MouseEvent) => {
      const d = pal.current;
      if (d && d.open && !d.contains(e.target as Node)) d.open = false;
    };
    document.addEventListener("click", h);
    return () => document.removeEventListener("click", h);
  }, []);

  const stepZoom = (dir: 1 | -1) => {
    const next = stepGridZoom(dir, pg);
    updCfg((d) => { d.yz = next; });
  };

  const toggleMobileOpts = () => {
    setOptsOpen((v) => !v);
    if (grid && yz === "s") requestAnimationFrame(() => window.dispatchEvent(new Event("resize")));
  };

  return (
    <header className={"top" + (optsOpen ? " opts-open" : "")}>
      <div className="mbrand"><span className="logo"><Icon name="moon-star" /></span><span>আমল প্ল্যানার</span></div>
      <div className="ctx" style={{ display: hide ? "none" : "" }}>
        <div className={"hgrp" + (grid ? " m-sec" : "")}>
          <button className="ib" type="button" aria-label="আগের মাস" onClick={() => ui.nav(-1)}><Icon name="chevron-left" /></button>
          <select aria-label="মাস" value={M} onChange={(e) => { ui.closePopup(); ui.setM(+e.target.value); }}>
            {MB.map((m, i) => <option key={i} value={i}>{m}</option>)}
          </select>
          <button className="ib" type="button" aria-label="পরের মাস" onClick={() => ui.nav(1)}><Icon name="chevron-right" /></button>
        </div>
        <select aria-label="বছর" value={Y} onChange={(e) => ui.setY(+e.target.value)}>
          {ui.years.map((y) => <option key={y} value={y}>{y}</option>)}
        </select>
        <select className="m-sec" aria-label="সপ্তাহ শুরু" value={cfg.ws} style={{ display: pg === "h" ? "none" : "" }} onChange={(e) => updCfg((d) => { d.ws = +e.target.value; })}>
          <option value="6">শনিবার থেকে শুরু</option>
          <option value="0">রবিবার থেকে শুরু</option>
          <option value="1">সোমবার থেকে শুরু</option>
        </select>
        <button className="ib lb" type="button" onClick={() => ui.setView(view === "y" ? "m" : "y")}>
          {view === "y" ? <><Icon name="file" /><span>এক মাস</span></> : <><Icon name="calendar-range" /><span>পুরো বছর</span></>}
        </button>
        <select id="yg" className="m-sec" aria-label="বছরের লেআউট" value={cfg.yg || "3"} style={{ display: view === "y" ? "" : "none" }} onChange={(e) => updCfg((d) => { d.yg = e.target.value as "l" | "3" | "4" | "6"; })}>
          <option value="3">৩ সারি (৪×৩)</option>
          <option value="4">৪ সারি (৩×৪)</option>
          <option value="6">৬ সারি (২×৬)</option>
          <option value="l">লম্বা তালিকা</option>
        </select>
        <div className="zgrp" role="group" aria-label="জুম নিয়ন্ত্রণ" style={{ display: grid ? "" : "none" }}>
          <button
            className="ib" type="button" aria-label="জুম কমান" title="জুম কমান"
            disabled={yz === String(GRID_ZOOM_STEPS[0])}
            onClick={() => stepZoom(-1)}
          >
            <Icon name="minus" />
          </button>
          <select id="zy" aria-label="বছরের জুম" value={yz} onChange={(e) => updCfg((d) => { d.yz = e.target.value; })}>
            <option value="w">জুম: প্রস্থে ফিট</option>
            <option value="s">জুম: পুরো স্ক্রিনে ফিট</option>
            {GRID_ZOOM_STEPS.map((z) => (
              <option key={z} value={String(z)}>{Math.round(z * 100).toLocaleString("bn-BD")}%</option>
            ))}
            {isCustomYz && (
              <option value={yz}>{Math.round((+yz || 0) * 100).toLocaleString("bn-BD")}%</option>
            )}
          </select>
          <button
            className="ib" type="button" aria-label="জুম বাড়ান" title="জুম বাড়ান"
            disabled={yz === String(GRID_ZOOM_STEPS[GRID_ZOOM_STEPS.length - 1])}
            onClick={() => stepZoom(1)}
          >
            <Icon name="plus" />
          </button>
        </div>
        <button
          className="ib lb m-sec" type="button" style={{ display: grid ? "" : "none" }} title="প্রস্থে ফিট করুন"
          onClick={() => {
            updCfg((d) => { d.yz = "w"; });
            document.querySelector(".sheet-scroll")?.scrollTo(0, 0);
            window.scrollTo(0, 0);
          }}
        >
          <Icon name="contrast" /><span>ফিট</span>
        </button>
        <button className={"ib lb m-sec" + (ui.MD.on ? " pri" : "")} type="button" style={{ display: pg === "c" || pg === "b" ? "" : "none" }} onClick={md.toggleMode}>
          <Icon name="calendar-plus" /><span>বহু তারিখে কাজ</span>
        </button>
        <select id="zm" className="m-sec" aria-label="জুম" style={{ display: grid ? "none" : "" }} value={cfg.zoom || "a"} onChange={(e) => updCfg((d) => { d.zoom = e.target.value; })}>
          <option value="a">জুম: অটো</option>
          <option value="0.5">৫০%</option>
          <option value="0.75">৭৫%</option>
          <option value="1">১০০%</option>
          <option value="1.25">১২৫%</option>
        </select>
        <button
          className={"ib lb mopts-btn" + (optsOpen ? " on" : "")}
          type="button"
          aria-expanded={optsOpen}
          aria-label="আরও অপশন"
          onClick={toggleMobileOpts}
        >
          <Icon name="sliders" /><span>অপশন</span>
        </button>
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

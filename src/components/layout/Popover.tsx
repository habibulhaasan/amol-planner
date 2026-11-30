"use client";
import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { DEF, DF, MB } from "@/lib/constants";
import { buildCats, DEFAULT_HABIT_COUNT } from "@/lib/defaults";
import { exportPdf, type PdfKind } from "@/lib/pdf";
import { clone } from "@/lib/utils";
import Icon from "@/components/common/Icon";
import ConfirmBtn from "@/components/common/ConfirmBtn";

function PdfPopup() {
  const ui = useUi();
  const { cfg } = usePlanner();
  const { pg, M, Y } = ui;
  const run = async (kind: PdfKind) => {
    ui.closePopup();
    ui.closeMd();
    try {
      await exportPdf(kind, { pg, M, Y, theme: cfg.theme, render: ui.setPdfJob, msg: ui.msg });
    } catch {
      ui.msg("PDF বানানো যায়নি। Print বাটন দিয়ে “Save as PDF” করুন।");
    }
  };
  const label = pg === "h" ? "অভ্যাস ট্র্যাকার" : "ক্যালেন্ডার (ল্যান্ডস্কেপ)";
  return (
    <>
      <div className="all"><b>PDF ডাউনলোড</b></div>
      {pg !== "b" && (
        <>
          <button type="button" className="all" onClick={() => run("p1")}>এই মাস: {label} (১ পাতা)</button>
          <button type="button" className="all" onClick={() => run("p12")}>পুরো বছর: {pg === "h" ? "অভ্যাস ট্র্যাকার" : "ক্যালেন্ডার"} (১২ পাতা)</button>
        </>
      )}
      <button type="button" className="all" onClick={() => run("pb1")}>এই মাস: দুটো পাতাই (অভ্যাস + ক্যালেন্ডার)</button>
      <button type="button" className="all" onClick={() => run("pb12")}>পুরো বছর: দুটো পাতাই (২৪ পাতা)</button>
    </>
  );
}

function ScopePopup({ m }: { m: number }) {
  const P = usePlanner();
  const ui = useUi();
  const y = ui.Y;
  const S = P.st(y, m);
  const [src, setSrc] = useState((m + 11) % 12);
  const [copyTasks, setCopyTasks] = useState(false);
  return (
    <>
      <div className="all"><b>{MB[m]} {y}</b>: এই মাসের অভ্যাস তালিকা</div>
      <ConfirmBtn
        className={"all " + (S.cats ? "" : "on")} enabled={!!S.cats} persistArm
        armedLabel="নিশ্চিত? এই মাসের আলাদা তালিকা মুছে যাবে"
        onConfirm={() => P.updMonth(y, m, (d) => { delete d.cats; })}
      >সব মাসে একই তালিকা</ConfirmBtn>
      <button
        type="button" className={"all " + (S.cats ? "on" : "")}
        onClick={() => { if (!S.cats) P.updMonth(y, m, (d) => { d.cats = clone(P.cfg.cats); }); }}
      >শুধু এই মাসের আলাদা তালিকা</button>
      <div className="all" style={{ fontSize: 13 }}>অন্য মাসের তালিকা এখানে কপি করুন:</div>
      <select aria-label="মাস" value={src} onChange={(e) => setSrc(+e.target.value)}>
        {MB.map((x, i) => <option key={i} value={i}>{x}</option>)}
      </select>
      <button
        type="button"
        onClick={() => {
          const s = P.st(y, src);
          P.updMonth(y, m, (d) => {
            d.cats = clone(s.cats || P.cfg.cats);
            if (copyTasks) d.t = s.t.map((x) => ({ t: x.t, d: false }));
          });
        }}
      >কপি</button>
      <label className="all">
        <input type="checkbox" checked={copyTasks} onChange={(e) => setCopyTasks(e.target.checked)} />কাজের তালিকাও কপি করুন (টিক ছাড়া)
      </label>
      <ConfirmBtn
        className="all" persistArm armedLabel="নিশ্চিত? সাধারণ তালিকা ডিফল্টে ফিরবে"
        onConfirm={() => { P.updCfg((d) => { d.cats = buildCats(); }); ui.closePopup(); }}
      ><Icon name="rotate-ccw" />ডিফল্ট তালিকায় ফিরুন (সব মাসের সাধারণ তালিকা)</ConfirmBtn>
    </>
  );
}

function DefsPopup({ m }: { m: number }) {
  const P = usePlanner();
  const ui = useUi();
  const y = ui.Y;
  const S = P.st(y, m);
  const addDefaults = () => {
    let n = 0;
    DEF.forEach((c) => {
      let cat = P.cats(y, m).find((x) => x.n === c.n);
      const existing = new Set(cat ? cat.h.map((h) => h.n) : []);
      const missing = c.h.filter((nm) => !existing.has(nm));
      if (!missing.length) return;
      const ids = missing.map(() => P.newId());
      P.updCats(y, m, (L) => {
        let t = L.find((x) => x.n === c.n);
        if (!t) { t = { n: c.n, h: [] }; L.push(t); }
        missing.forEach((nm, i) => t!.h.push({ id: ids[i], n: nm, dw: [] }));
      });
      n += missing.length;
    });
    ui.closePopup();
    ui.msg(n ? n + "টি ডিফল্ট অভ্যাস যোগ হয়েছে" : "সব ডিফল্ট অভ্যাস আগে থেকেই আছে");
  };
  return (
    <>
      <div className="all"><b>{MB[m]}</b>: ডিফল্ট অভ্যাস তালিকা</div>
      <button type="button" className="all" onClick={addDefaults}><Icon name="plus" />ডিফল্ট অভ্যাস যোগ করুন (যেগুলো নেই শুধু সেগুলো)</button>
      <ConfirmBtn
        className="all" persistArm armedLabel="নিশ্চিত? বর্তমান তালিকা মুছে ডিফল্ট আসবে"
        onConfirm={() => {
          if (S.cats) P.updMonth(y, m, (d) => { d.cats = buildCats(); });
          else P.updCfg((d) => { d.cats = buildCats(); });
          ui.closePopup();
          ui.msg("ডিফল্ট তালিকা বসেছে");
        }}
      ><Icon name="rotate-ccw" />ডিফল্টে রিসেট (বর্তমান তালিকা মুছে নতুন)</ConfirmBtn>
      <div className="all" style={{ fontSize: 12, color: "#555" }}>
        ফজর, যোহর, আসর, মাগরিব, এশা ও স্পেশাল টাস্ক ({DEFAULT_HABIT_COUNT.toLocaleString("bn-BD")}টি অভ্যাস)। প্রযোজ্য: {S.cats ? "এই মাসের আলাদা তালিকা" : "সাধারণ তালিকা (সব মাস)"}
      </div>
    </>
  );
}

function DayPopup({ m, id }: { m: number; id: string }) {
  const P = usePlanner();
  const y = useUi().Y;
  const b = P.findHabit(y, m, id);
  if (!b) return null;
  const setDw = (fn: (dw: number[]) => number[]) =>
    P.updCats(y, m, (L) => { L.forEach((c) => c.h.forEach((x) => { if (x.id === id) x.dw = fn(x.dw || []); })); });
  return (
    <>
      {DF.map((n, w) => (
        <button key={w} type="button" className={b.dw && b.dw.includes(w) ? "on" : ""} onClick={() => setDw((a) => (a.includes(w) ? a.filter((v) => v !== w) : [...a, w]))}>{n}</button>
      ))}
      <button type="button" className="all" onClick={() => setDw(() => [])}>সব দিন (কোনো বাধা নেই)</button>
    </>
  );
}

export default function Popover() {
  const ui = useUi();
  const ref = useRef<HTMLDivElement>(null);
  const popup = ui.popup;
  const [, tick] = useState(0);

  const place = () => {
    const d = ref.current;
    if (!d || !popup) return;
    if (!popup.anchor.isConnected) { ui.closePopup(); return; }
    const r = popup.anchor.getBoundingClientRect();
    const w = d.offsetWidth, h = d.offsetHeight;
    let top = r.bottom + 4;
    if (top + h > innerHeight - 8) top = Math.max(8, r.top - h - 4);
    d.style.top = top + "px";
    d.style.left = Math.min(Math.max(8, r.right - w), innerWidth - w - 8) + "px";
  };
  useLayoutEffect(place);

  useEffect(() => {
    if (!popup) return;
    const onScroll = () => place();
    window.addEventListener("scroll", onScroll, true);
    window.addEventListener("resize", onScroll);
    const onClick = (e: MouseEvent) => {
      const inside = e.composedPath().some(
        (n) => n instanceof HTMLElement && (n.classList.contains("ed") || n.classList.contains("dp") || n.classList.contains("sc") || n.id === "pm")
      );
      if (!inside) ui.closePopup();
    };
    document.addEventListener("click", onClick);
    return () => {
      window.removeEventListener("scroll", onScroll, true);
      window.removeEventListener("resize", onScroll);
      document.removeEventListener("click", onClick);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [popup]);
  void tick;

  if (!popup) return null;
  return (
    <div className="dp" id="dp" role="dialog" aria-label="পপআপ" ref={ref} style={{ display: "flex" }}>
      {popup.kind === "pdf" && <PdfPopup />}
      {popup.kind === "scope" && <ScopePopup m={popup.m!} />}
      {popup.kind === "defs" && <DefsPopup m={popup.m!} />}
      {popup.kind === "day" && <DayPopup m={popup.m!} id={popup.id!} />}
    </div>
  );
}

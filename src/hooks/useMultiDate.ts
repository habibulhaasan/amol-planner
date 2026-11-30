"use client";
import { usePlanner } from "@/context/PlannerContext";
import { emptyMD, useUi } from "@/context/UiContext";
import { dim, iso, uid } from "@/lib/utils";

/** Multi-date task adding (select many calendar dates, add one task to all of them). */
export function useMultiDate() {
  const P = usePlanner();
  const ui = useUi();
  const { MD, setMD, Y, M, view, msg, closeMd } = ui;

  const visibleMonths = () => (view === "y" ? [...Array(12).keys()] : [M]);

  const toggleMode = () => {
    if (MD.on) { closeMd(); return; }
    setMD((s) => ({ ...s, on: true }));
    ui.focus("#mdt");
  };
  const open = () => { setMD((s) => ({ ...s, on: true })); ui.focus("#mdt"); };
  const startCopy = (text: string) => {
    setMD({ on: true, text, sel: new Set(), mo: new Set(), days: new Set() });
    msg("এখন যে যে তারিখে চান সেই ঘরগুলোতে ক্লিক করুন");
  };

  const togDay = (m: number, d: number) =>
    setMD((s) => {
      const on = !s.sel.has(iso(Y, m, d));
      const ms = new Set<number>(Array.from(s.mo).concat(m));
      const days = new Set(s.days);
      const sel = new Set(s.sel);
      if (on) days.add(d); else days.delete(d);
      ms.forEach((x) => {
        if (d <= dim(Y, x)) { const k = iso(Y, x, d); if (on) sel.add(k); else sel.delete(k); }
      });
      return { ...s, days, sel };
    });

  const datesOf = (w?: number) => {
    const out: string[] = [];
    (MD.mo.size ? Array.from(MD.mo).sort((a, b) => a - b) : visibleMonths()).forEach((m) => {
      for (let d = 1; d <= dim(Y, m); d++) if (w === undefined || new Date(Y, m, d).getDay() === w) out.push(iso(Y, m, d));
    });
    return out;
  };
  const toggleSet = (dates: string[]) => {
    const all = dates.every((k) => MD.sel.has(k));
    setMD((s) => {
      const sel = new Set(s.sel);
      dates.forEach((k) => (all ? sel.delete(k) : sel.add(k)));
      return { ...s, sel };
    });
  };
  const toggleWeekday = (w: number) => toggleSet(datesOf(w));
  const toggleAllDays = () => toggleSet(datesOf());
  const clearSel = () => setMD((s) => ({ ...s, sel: new Set(), days: new Set() }));

  const toggleMonth = (x: number | "all") => {
    setMD((s) => {
      const mo = new Set(s.mo);
      const sel = new Set(s.sel);
      const addM = (m: number) => { mo.add(m); s.days.forEach((d) => { if (d <= dim(Y, m)) sel.add(iso(Y, m, d)); }); };
      const delM = (m: number) => { mo.delete(m); for (let d = 1; d <= dim(Y, m); d++) sel.delete(iso(Y, m, d)); };
      if (x === "all") {
        if (mo.size === 12) Array.from(mo).forEach(delM);
        else for (let m = 0; m < 12; m++) if (!mo.has(m)) addM(m);
      } else if (mo.has(x)) delM(x);
      else addM(x);
      return { ...s, mo, sel };
    });
    if (x !== "all" && !MD.mo.has(x) && M !== x) ui.setM(x);
  };

  const add = () => {
    const t = MD.text.trim();
    if (!t) { msg("আগে কাজের নাম লিখুন"); ui.focus("#mdt"); return; }
    if (!MD.sel.size) { msg("কমপক্ষে একটি তারিখ বাছুন"); return; }
    const byMonth = new Map<string, number[]>();
    MD.sel.forEach((k) => {
      const [yy, mm, dd] = k.split("-").map(Number);
      const key = yy + "-" + (mm - 1);
      byMonth.set(key, (byMonth.get(key) || []).concat(dd));
    });
    let n = 0, skip = 0;
    byMonth.forEach((days, key) => {
      const [yy, mm] = key.split("-").map(Number);
      P.updCal(yy, mm, (c) => {
        days.forEach((d) => {
          const arr = c.d[d] || (c.d[d] = []);
          if (arr.some((x) => x.t === t)) { skip++; return; }
          arr.push({ u: uid(), t, d: false });
          n++;
        });
      });
    });
    setMD(emptyMD());
    msg(n + "টি তারিখে “" + t + "” যোগ হয়েছে" + (skip ? " (" + skip + "টিতে আগে থেকেই ছিল)" : ""));
  };

  return { toggleMode, open, startCopy, togDay, toggleWeekday, toggleAllDays, clearSel, toggleMonth, add };
}

import { DF, MB, WD } from "./constants";
import type { CalTask, Habit, Sched } from "./types";

export const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
export const clone = <T,>(o: T): T => JSON.parse(JSON.stringify(o));
export const monthKey = (y: number, m: number) => y + "-" + m;
export const iso = (y: number, m: number, d: number) =>
  y + "-" + String(m + 1).padStart(2, "0") + "-" + String(d).padStart(2, "0");
export const dim = (y: number, m: number) => new Date(y, m + 1, 0).getDate();
export const fdw = (y: number, m: number) => new Date(y, m, 1).getDay();
export const pIso = (t: string) => {
  const [y, m, d] = t.split("-").map(Number);
  return new Date(y, m - 1, d);
};
export const fIso = (t: Date) => iso(t.getFullYear(), t.getMonth(), t.getDate());

/** Is the habit scheduled on this date? */
export function ok(b: Sched, m: number, d: number, y: number): boolean {
  const t = iso(y, m, d);
  if (b.dates && b.dates.length) return b.dates.includes(t);
  if (b.dw && b.dw.length && !b.dw.includes(new Date(y, m, d).getDay())) return false;
  if (b.mo && b.mo.length && !b.mo.includes(m)) return false;
  if (b.from && t < b.from) return false;
  if (b.to && t > b.to) return false;
  return true;
}

/** Does the habit appear at all in this month? */
export function vis(b: Sched, y: number, m: number): boolean {
  const n = dim(y, m);
  for (let d = 1; d <= n; d++) if (ok(b, m, d, y)) return true;
  return false;
}

export const dlab = (b: Habit) =>
  !b.dw || !b.dw.length ? "দিন" : b.dw.length > 3 ? b.dw.length + " দিন" : [...b.dw].sort().map((w) => WD[w]).join("·");

export function sumTxt(b: Sched): string {
  const p: string[] = [];
  if (b.dates && b.dates.length) p.push(b.dates.length + "টি নির্দিষ্ট তারিখ");
  else {
    if (b.mo && b.mo.length)
      p.push("মাস: " + (b.mo.length > 3 ? b.mo.length + "টি" : [...b.mo].sort((x, y) => x - y).map((i) => MB[i]).join("·")));
    if (b.dw && b.dw.length)
      p.push("বার: " + (b.dw.length > 3 ? b.dw.length + "টি" : [...b.dw].sort().map((i) => DF[i]).join("·")));
    if (b.from || b.to) p.push((b.from || "…") + " → " + (b.to || "…"));
  }
  return p.join(" · ") || "প্রতিদিন, সব মাস";
}

/** Dates (y, m0, d) matched by a schedule. */
export function matchDates(
  x: { dw: number[]; mo: number[]; from: string; to: string; dates: string[] },
  y0: number
): [number, number, number][] {
  const out: [number, number, number][] = [];
  if (x.dates.length) {
    x.dates.forEach((t) => {
      const [y, m, d] = t.split("-").map(Number);
      out.push([y, m - 1, d]);
    });
    return out;
  }
  const a = new Date((x.from || y0 + "-01-01") + "T00:00:00");
  const z = new Date((x.to || y0 + "-12-31") + "T00:00:00");
  for (let t = new Date(a), k = 0; t <= z && k < 1500; t.setDate(t.getDate() + 1), k++) {
    const y = t.getFullYear(), m = t.getMonth(), d = t.getDate();
    if (ok(x, m, d, y)) out.push([y, m, d]);
  }
  return out;
}

export const mv = <T,>(arr: T[], i: number, j: number) => {
  if (j >= 0 && j < arr.length) [arr[i], arr[j]] = [arr[j], arr[i]];
};

export const mix = (h: string, t: number) =>
  "#" + [1, 3, 5].map((i) => Math.round(255 - (255 - parseInt(h.substring(i, i + 2), 16)) * t).toString(16).padStart(2, "0")).join("");
export const lum = (h: string) =>
  (0.299 * parseInt(h.substring(1, 3), 16) + 0.587 * parseInt(h.substring(3, 5), 16) + 0.114 * parseInt(h.substring(5, 7), 16)) / 255;

/** CSS variables that colour a printable sheet. */
export const themeVars = (theme: string) =>
  ({ "--ac": theme, "--ac2": mix(theme, 0.14), "--ac3": mix(theme, 0.07), "--on": lum(theme) > 0.65 ? "#111" : "#fff" }) as Record<string, string>;

export const greet = () => {
  const h = new Date().getHours();
  return h < 4 ? "শুভ রাত্রি" : h < 12 ? "শুভ সকাল" : h < 15 ? "শুভ দুপুর" : h < 18 ? "শুভ বিকাল" : "শুভ সন্ধ্যা";
};

/** Format "HH:mm" into compact Bengali 12-hour label (e.g. "২:৩০ PM"). */
export function fmtTimeBn(tm?: string): string {
  if (!tm || !/^\d{2}:\d{2}$/.test(tm)) return "";
  const [hh, mm] = tm.split(":").map(Number);
  const ap = hh >= 12 ? "PM" : "AM";
  const h12 = hh % 12 || 12;
  return `${h12.toLocaleString("bn-BD")}:${String(mm).padStart(2, "0").replace(/\d/g, (d) => "০১২৩৪৫৬৭৮৯"[+d])} ${ap}`;
}

/** Sort calendar tasks chronologically by time ("HH:mm"), keeping untimed tasks after timed ones. */
export function sortCalTasks(tasks: CalTask[]): CalTask[] {
  return [...tasks].sort((a, b) => {
    if (a.tm && b.tm) return a.tm.localeCompare(b.tm);
    if (a.tm) return -1;
    if (b.tm) return 1;
    return 0;
  });
}

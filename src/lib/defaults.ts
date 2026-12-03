import { DEF } from "./constants";
import type { CalState, Category, Config, MonthState } from "./types";

export function buildCats(): Category[] {
  let id = 0;
  return DEF.map((c) => ({ n: c.n, h: c.h.map((x) => ({ id: "d" + ++id, n: x, dw: [] })) }));
}

export const DEFAULT_HABIT_COUNT = DEF.reduce((a, c) => a + c.h.length, 0);

export function buildDefaultConfig(): Config {
  return {
    id: 0,
    ver: 2,
    ui3: 1,
    title: "মাসিক অভ্যাস ট্র্যাকার",
    ctitle: "মাসিক ক্যালেন্ডার প্ল্যানার",
    theme: "#1f6f54",
    view: "m",
    pg: "d",
    startPg: "d",
    ntf: true,
    dn: 1,
    ws: 6,
    yg: "3",
    yz: "w",
    cats: buildCats(),
  };
}

const fixCats = (cats: any[]): Category[] =>
  (cats || []).map((c) => ({
    n: String(c.n ?? ""),
    h: (c.h || []).map((b: any) => ({ ...b, dw: Array.isArray(b.dw) ? b.dw : [] })),
  }));

export function normalizeConfig(raw: any): Config {
  const d = buildDefaultConfig();
  const c: Config = { ...d, ...(raw || {}) };
  c.title = c.title || d.title;
  c.ctitle = c.ctitle || d.ctitle;
  c.theme = c.theme || d.theme;
  c.view = c.view === "y" ? "y" : "m";
  c.pg = (["d", "h", "c", "b", "i", "t", "s"].includes(c.pg) ? c.pg : "h") as Config["pg"];
  c.startPg = (["d", "h", "c", "b", "i", "t", "s", "last"].includes(c.startPg as string) ? c.startPg : "d") as Config["startPg"];
  c.ntf = c.ntf !== false;
  c.ws = typeof c.ws === "number" ? c.ws : 6;
  c.dn = c.dn || 1;
  c.yz = c.yz || "w";
  c.yg = (["l", "3", "4", "6"].includes(c.yg as string) ? c.yg : "3") as Config["yg"];
  c.cats = raw && Array.isArray(raw.cats) ? fixCats(raw.cats) : d.cats;
  return c;
}

export function normalizeMonth(raw: any): MonthState {
  const s: MonthState = { c: raw?.c || {}, t: raw?.t || [], nt: raw?.nt || "" };
  if (raw?.nl) s.nl = raw.nl;
  if (Array.isArray(raw?.cats)) s.cats = fixCats(raw.cats);
  return s;
}

export function normalizeCal(raw: any): CalState {
  return { d: raw?.d || {}, nt: raw?.nt || "" };
}

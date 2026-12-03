"use client";
import {
  createContext, useCallback, useContext, useEffect, useMemo, useRef, useState,
  type Dispatch, type ReactNode, type SetStateAction,
} from "react";
import { usePlanner } from "./PlannerContext";
import type { FormState, PageKey, ViewMode } from "@/lib/types";
import type { PdfJob } from "@/lib/pdf";
import { fIso, lum, mix } from "@/lib/utils";

export interface MDState {
  on: boolean;
  text: string;
  sel: Set<string>;
  mo: Set<number>;
  days: Set<number>;
}
export const emptyMD = (): MDState => ({ on: false, text: "", sel: new Set(), mo: new Set(), days: new Set() });

export type PopupKind = "pdf" | "scope" | "defs" | "day";
export interface Popup {
  kind: PopupKind;
  m?: number;
  id?: string;
  anchor: HTMLElement;
}

export const initialForm = (): FormState => ({
  type: "h", name: "", cat: "0", newcat: "", mo: [], dw: [], from: "", to: "", dates: [], edit: null, arm: false, open: false,
});

export interface UiApi {
  Y: number; setY: (y: number) => void;
  M: number; setM: (m: number) => void;
  years: number[];
  pg: PageKey; setPg: (p: PageKey) => void;
  view: ViewMode; setView: (v: ViewMode) => void;
  nav: (d: number) => void;
  popup: Popup | null; closePopup: () => void;
  togglePopup: (kind: PopupKind, anchor: HTMLElement, extra?: { m?: number; id?: string }) => void;
  MD: MDState; setMD: Dispatch<SetStateAction<MDState>>; closeMd: () => void;
  pdfJob: PdfJob | null; setPdfJob: (j: PdfJob | null) => void;
  dailyStart: string; setDailyStart: (s: string) => void;
  form: FormState; setForm: Dispatch<SetStateAction<FormState>>;
  toast: { text: string; on: boolean }; msg: (t: string) => void;
  dark: boolean; toggleDark: () => void;
  setTheme: (h: string) => void;
  focus: (sel: string) => void;
}

const Ctx = createContext<UiApi | null>(null);

export function UiProvider({ children }: { children: ReactNode }) {
  const P = usePlanner();
  const { cfg, updCfg } = P;
  const now = useMemo(() => new Date(), []);
  const [Y, setYState] = useState(now.getFullYear());
  const [M, setM] = useState(now.getMonth());
  const [popup, setPopup] = useState<Popup | null>(null);
  const [MD, setMD] = useState<MDState>(emptyMD);
  const [pdfJob, setPdfJob] = useState<PdfJob | null>(null);
  const [dailyStart, setDailyStart] = useState(() => fIso(new Date()));
  const [form, setForm] = useState<FormState>(initialForm);
  const [toast, setToast] = useState({ text: "", on: false });
  const [focusSel, setFocusSel] = useState<string | null>(null);
  const [darkPref, setDarkPref] = useState<"dark" | "light" | null>(null);
  const [sysDark, setSysDark] = useState(false);
  const toastTimer = useRef<number | undefined>(undefined);

  const [pg, setPgState] = useState<PageKey>(() => {
    const sp = cfg.startPg;
    if (sp && sp !== "last") return sp;
    return (cfg.pg || "d") as PageKey;
  });
  const view = (cfg.view || "m") as ViewMode;
  const dark = darkPref ? darkPref === "dark" : sysDark;

  const years = useMemo(() => {
    const a: number[] = [];
    for (let y = now.getFullYear() - 1; y <= now.getFullYear() + 3; y++) a.push(y);
    if (!a.includes(Y)) a.push(Y);
    return a.sort((x, y) => x - y);
  }, [now, Y]);

  const msg = useCallback((t: string) => {
    setToast({ text: t, on: true });
    window.clearTimeout(toastTimer.current);
    toastTimer.current = window.setTimeout(() => setToast((s) => ({ ...s, on: false })), 3400);
  }, []);

  const closePopup = useCallback(() => setPopup(null), []);
  const togglePopup = useCallback<UiApi["togglePopup"]>((kind, anchor, extra = {}) => {
    setPopup((p) => (p && p.kind === kind && p.m === extra.m && p.id === extra.id ? null : { kind, anchor, ...extra }));
  }, []);
  const closeMd = useCallback(() => setMD(emptyMD()), []);

  const setPg = useCallback((p: PageKey) => { setPopup(null); setPgState(p); updCfg((d) => { d.pg = p; }); }, [updCfg]);
  const setView = useCallback((v: ViewMode) => { setPopup(null); updCfg((d) => { d.view = v; }); }, [updCfg]);
  const setY = useCallback((y: number) => { setPopup(null); setMD((s) => ({ ...s, sel: new Set(), days: new Set() })); setYState(y); }, []);
  const nav = useCallback((d: number) => {
    setPopup(null);
    let ny = Y, nm = M + d;
    if (nm < 0) { nm = 11; ny--; } else if (nm > 11) { nm = 0; ny++; }
    setYState(ny); setM(nm);
  }, [Y, M]);
  const setTheme = useCallback((h: string) => updCfg((d) => { d.theme = h; }), [updCfg]);
  const toggleDark = useCallback(() => setDarkPref(dark ? "light" : "dark"), [dark]);
  const focus = useCallback((sel: string) => setFocusSel(sel), []);

  // focus helper (replaces the old doFocus)
  useEffect(() => {
    if (!focusSel) return;
    const el = document.querySelector<HTMLElement>(focusSel);
    setFocusSel(null);
    if (el) { el.focus(); (el as any).select?.(); }
  });

  // system dark-mode
  useEffect(() => {
    const mq = window.matchMedia("(prefers-color-scheme: dark)");
    const h = () => setSysDark(mq.matches);
    h();
    mq.addEventListener("change", h);
    return () => mq.removeEventListener("change", h);
  }, []);

  // theme colours + dark attribute (old applyUi)
  useEffect(() => {
    const r = document.documentElement;
    if (darkPref) r.dataset.theme = darkPref; else delete r.dataset.theme;
    let a = cfg.theme;
    if (dark && lum(a) < 0.45) a = mix(a, 0.58);
    const on = lum(a) > 0.62 ? "#111" : "#fff";
    const stk = on === "#111" ? "%23111" : "white";
    r.style.setProperty("--ac", a);
    r.style.setProperty("--on", on);
    r.style.setProperty(
      "--chk",
      `url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='${stk}' stroke-width='3.4' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M5 12.5l4.5 4.5L19 7.5'/%3E%3C/svg%3E")`
    );
  }, [cfg.theme, dark, darkPref]);

  // body classes used by CSS (mobile FAB, multi-date selection mode)
  useEffect(() => {
    document.body.classList.toggle("calpg", pg === "c" || pg === "b");
    document.body.classList.toggle("mdon", MD.on && (pg === "c" || pg === "b"));
  }, [pg, MD.on]);
  useEffect(() => { if (MD.on && pg !== "c" && pg !== "b") closeMd(); }, [pg, MD.on, closeMd]);

  const value = useMemo<UiApi>(
    () => ({
      Y, setY, M, setM, years, pg, setPg, view, setView, nav, popup, closePopup, togglePopup, MD, setMD, closeMd,
      pdfJob, setPdfJob, dailyStart, setDailyStart, form, setForm, toast, msg, dark, toggleDark, setTheme, focus,
    }),
    [Y, M, years, pg, view, popup, MD, pdfJob, dailyStart, form, toast, dark, setY, setPg, setView, nav, closePopup, togglePopup, closeMd, msg, toggleDark, setTheme, focus]
  );
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export const useUi = () => {
  const c = useContext(Ctx);
  if (!c) throw new Error("useUi outside UiProvider");
  return c;
};

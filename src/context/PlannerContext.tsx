"use client";
/**
 * Planner data layer.
 *
 * Firestore layout (all under users/{uid}):
 *   meta/config          → Config   (title, theme, week start, shared habit list …)
 *   habits/{YYYY-M}      → MonthState (ticks, task list, note, optional month-only habit list)
 *   calendar/{YYYY-M}    → CalState   (calendar tasks per day, note)
 *
 * Edits are applied optimistically in memory (immer), then written to Firestore
 * with a short debounce. Real-time listeners keep other devices/tabs in sync.
 */
import { createContext, useContext, useEffect, useMemo, useReducer, useRef, useState, type ReactNode } from "react";
import { produce, type Draft } from "immer";
import { collection, doc, onSnapshot, setDoc } from "firebase/firestore";
import { getDb, getPersistenceStatus } from "@/lib/firebase";
import type { CalState, Category, Config, Habit, MonthState } from "@/lib/types";
import { buildDefaultConfig, normalizeCal, normalizeConfig, normalizeMonth } from "@/lib/defaults";
import { monthKey } from "@/lib/utils";

type Kind = "cfg" | "h" | "c";
const EMPTY_MONTH: MonthState = { c: {}, t: [], nt: "" };
const EMPTY_CAL: CalState = { d: {}, nt: "" };
const SAVE_DELAY = 700;

export interface PlannerApi {
  cfg: Config;
  months: Record<string, MonthState>;
  cal: Record<string, CalState>;
  st: (y: number, m: number) => MonthState;
  cst: (y: number, m: number) => CalState;
  /** The habit/category list that applies to the month (own list or shared one). */
  cats: (y: number, m: number) => Category[];
  findHabit: (y: number, m: number, id: string) => Habit | undefined;
  updCfg: (fn: (d: Draft<Config>) => void) => void;
  updMonth: (y: number, m: number, fn: (d: Draft<MonthState>) => void) => void;
  updCal: (y: number, m: number, fn: (d: Draft<CalState>) => void) => void;
  updCats: (y: number, m: number, fn: (c: Draft<Category[]>) => void) => void;
  /** Apply to the shared list and every own-list of year y (used by edit/delete/add in the form). */
  updAllLists: (y: number, fn: (c: Draft<Category[]>) => void) => void;
  newId: () => string;
  setHabitDay: (y: number, m: number, id: string, d: number, on: boolean) => void;
  exportBackupJson: () => string;
  importBackupJson: (rawJson: string) => void;
}

const Ctx = createContext<PlannerApi | null>(null);

export function PlannerProvider({ uid, children }: { uid: string; children: ReactNode }) {
  const store = useRef({ cfg: buildDefaultConfig(), months: {} as Record<string, MonthState>, cal: {} as Record<string, CalState> }).current;
  const timers = useRef(new Map<string, number>()).current;
  const retryTimers = useRef(new Map<string, number>()).current;
  const retryAttempts = useRef(new Map<string, number>()).current;
  const writeSeq = useRef(new Map<string, number>()).current;
  const dirty = useRef(new Set<string>()).current;
  const [ver, bump] = useReducer((x: number) => x + 1, 0);
  const [ready, setReady] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [persistenceWarn, setPersistenceWarn] = useState<string | null>(null);

  const actions = useMemo(() => {
    const pathOf = (kind: Kind, key: string) =>
      kind === "cfg" ? doc(getDb(), "users", uid, "meta", "config") : doc(getDb(), "users", uid, kind === "h" ? "habits" : "calendar", key);

    const flush = async (id: string) => {
      timers.delete(id);
      const oldRetry = retryTimers.get(id);
      if (oldRetry) {
        clearTimeout(oldRetry);
        retryTimers.delete(id);
      }
      const seq = writeSeq.get(id) || 0;
      const [kind, key] = id.split("|") as [Kind, string];
      const data = kind === "cfg" ? store.cfg : kind === "h" ? store.months[key] : store.cal[key];
      if (!data) return;
      try {
        await setDoc(pathOf(kind, key), JSON.parse(JSON.stringify(data)));
        if ((writeSeq.get(id) || 0) === seq) {
          dirty.delete(id);
          retryAttempts.delete(id);
          if (dirty.size === 0) setError(null);
        }
      } catch (e: any) {
        setError(e?.message || "Firestore write failed");
        if ((writeSeq.get(id) || 0) === seq) {
          const attempt = (retryAttempts.get(id) || 0) + 1;
          retryAttempts.set(id, attempt);
          const delayMs = Math.min(30000, 3000 * Math.pow(2, Math.min(attempt - 1, 3)));
          retryTimers.set(
            id,
            window.setTimeout(() => {
              retryTimers.delete(id);
              if ((writeSeq.get(id) || 0) === seq) void flush(id);
            }, delayMs)
          );
        }
      }
    };
    const queue = (kind: Kind, key: string) => {
      const id = kind + "|" + key;
      dirty.add(id);
      writeSeq.set(id, (writeSeq.get(id) || 0) + 1);
      const old = timers.get(id);
      if (old) clearTimeout(old);
      const oldRetry = retryTimers.get(id);
      if (oldRetry) {
        clearTimeout(oldRetry);
        retryTimers.delete(id);
      }
      timers.set(id, window.setTimeout(() => flush(id), SAVE_DELAY));
    };
    const flushAll = () => {
      Array.from(timers.keys()).forEach((id) => {
        clearTimeout(timers.get(id));
        void flush(id);
      });
    };

    const updCfg: PlannerApi["updCfg"] = (fn) => {
      store.cfg = produce(store.cfg, (d) => { fn(d); });
      queue("cfg", "config");
      bump();
    };
    const updMonth: PlannerApi["updMonth"] = (y, m, fn) => {
      const k = monthKey(y, m);
      store.months = { ...store.months, [k]: produce(store.months[k] || { c: {}, t: [], nt: "" }, (d) => { fn(d); }) };
      queue("h", k);
      bump();
    };
    const updCal: PlannerApi["updCal"] = (y, m, fn) => {
      const k = monthKey(y, m);
      store.cal = { ...store.cal, [k]: produce(store.cal[k] || { d: {}, nt: "" }, (d) => { fn(d); }) };
      queue("c", k);
      bump();
    };
    const updCats: PlannerApi["updCats"] = (y, m, fn) => {
      const s = store.months[monthKey(y, m)];
      if (s && s.cats) updMonth(y, m, (d) => { fn(d.cats!); });
      else updCfg((d) => { fn(d.cats); });
    };
    const updAllLists: PlannerApi["updAllLists"] = (y, fn) => {
      updCfg((d) => { fn(d.cats); });
      Object.keys(store.months).forEach((k) => {
        const [yy, mm] = k.split("-").map(Number);
        if (yy === y && store.months[k].cats) updMonth(yy, mm, (d) => { fn(d.cats!); });
      });
    };
    const newId = () => {
      updCfg((d) => { d.id = (d.id || 0) + 1; });
      return "h" + store.cfg.id;
    };
    const setHabitDay: PlannerApi["setHabitDay"] = (y, m, id, d, on) => {
      updMonth(y, m, (s) => {
        const a = s.c[id] || [];
        s.c[id] = on ? Array.from(new Set([...a, d])) : a.filter((x) => x !== d);
      });
    };
    return { updCfg, updMonth, updCal, updCats, updAllLists, newId, setHabitDay, queue, flushAll };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [uid]);

  // Real-time listeners
  useEffect(() => {
    const db = getDb();
    const pStatus = getPersistenceStatus();
    if (pStatus.mode === "memory-fallback" && pStatus.error) {
      setPersistenceWarn(pStatus.error);
    }
    const got = { cfg: false, h: false, c: false };
    const done = (k: keyof typeof got) => {
      got[k] = true;
      if (got.cfg && got.h && got.c) setReady(true);
    };
    const fail = (e: any) => { setError(e?.message || "Firestore error"); setReady(true); };

    const unsubs = [
      onSnapshot(doc(db, "users", uid, "meta", "config"), (snap) => {
        const { hasPendingWrites, fromCache } = snap.metadata;
        if (snap.exists()) {
          if (!dirty.has("cfg|config") && !hasPendingWrites) {
            store.cfg = normalizeConfig(snap.data());
            bump();
          }
        } else if (!fromCache) {
          actions.queue("cfg", "config"); // first run: persist defaults
        }
        done("cfg");
      }, fail),
      onSnapshot(collection(db, "users", uid, "habits"), (snap) => {
        let changed = false;
        snap.docChanges().forEach((c) => {
          const key = c.doc.id;
          if (dirty.has("h|" + key) || c.doc.metadata.hasPendingWrites) return;
          if (c.type === "removed") { const n = { ...store.months }; delete n[key]; store.months = n; }
          else store.months = { ...store.months, [key]: normalizeMonth(c.doc.data()) };
          changed = true;
        });
        if (changed) bump();
        done("h");
      }, fail),
      onSnapshot(collection(db, "users", uid, "calendar"), (snap) => {
        let changed = false;
        snap.docChanges().forEach((c) => {
          const key = c.doc.id;
          if (dirty.has("c|" + key) || c.doc.metadata.hasPendingWrites) return;
          if (c.type === "removed") { const n = { ...store.cal }; delete n[key]; store.cal = n; }
          else store.cal = { ...store.cal, [key]: normalizeCal(c.doc.data()) };
          changed = true;
        });
        if (changed) bump();
        done("c");
      }, fail),
    ];
    const onHide = () => { if (document.visibilityState === "hidden") actions.flushAll(); };
    window.addEventListener("pagehide", actions.flushAll);
    document.addEventListener("visibilitychange", onHide);
    return () => {
      actions.flushAll();
      Array.from(retryTimers.values()).forEach((t) => clearTimeout(t));
      retryTimers.clear();
      unsubs.forEach((u) => u());
      window.removeEventListener("pagehide", actions.flushAll);
      document.removeEventListener("visibilitychange", onHide);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [uid]);

  const value = useMemo<PlannerApi>(() => {
    const st = (y: number, m: number) => store.months[monthKey(y, m)] || EMPTY_MONTH;
    const cst = (y: number, m: number) => store.cal[monthKey(y, m)] || EMPTY_CAL;
    const cats = (y: number, m: number) => st(y, m).cats || store.cfg.cats;
    const findHabit = (y: number, m: number, id: string) => {
      for (const c of cats(y, m)) {
        const b = c.h.find((x) => x.id === id);
        if (b) return b;
      }
    };
    const exportBackupJson = () =>
      JSON.stringify(
        {
          app: "Amol Planner",
          exportedAt: new Date().toISOString(),
          config: store.cfg,
          habits: store.months,
          calendar: store.cal,
        },
        null,
        2
      );
    const importBackupJson = (rawJson: string) => {
      const parsed = JSON.parse(rawJson);
      if (!parsed || typeof parsed !== "object") throw new Error("Invalid backup JSON");
      if (parsed.config && typeof parsed.config === "object") {
        store.cfg = normalizeConfig(parsed.config);
        actions.queue("cfg", "config");
      }
      if (parsed.habits && typeof parsed.habits === "object") {
        const nextMonths = { ...store.months };
        Object.entries(parsed.habits).forEach(([k, v]) => {
          if (v && typeof v === "object") {
            nextMonths[k] = normalizeMonth(v);
            actions.queue("h", k);
          }
        });
        store.months = nextMonths;
      }
      if (parsed.calendar && typeof parsed.calendar === "object") {
        const nextCal = { ...store.cal };
        Object.entries(parsed.calendar).forEach(([k, v]) => {
          if (v && typeof v === "object") {
            nextCal[k] = normalizeCal(v);
            actions.queue("c", k);
          }
        });
        store.cal = nextCal;
      }
      bump();
    };
    return { cfg: store.cfg, months: store.months, cal: store.cal, st, cst, cats, findHabit, ...actions, exportBackupJson, importBackupJson };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ver, actions]);

  if (!ready) return <div className="center-screen"><div className="spin" aria-label="লোড হচ্ছে" /></div>;
  return (
    <Ctx.Provider value={value}>
      {persistenceWarn && <div className="errbar" role="alert">⚠ {persistenceWarn}</div>}
      {error && <div className="errbar" role="alert">⚠ {error}</div>}
      {children}
    </Ctx.Provider>
  );
}

export const usePlanner = () => {
  const c = useContext(Ctx);
  if (!c) throw new Error("usePlanner outside PlannerProvider");
  return c;
};

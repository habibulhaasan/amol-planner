"use client";
import { Fragment, memo, useCallback } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { MB, WD } from "@/lib/constants";
import { dim, dlab, fdw, mv, ok, vis } from "@/lib/utils";
import type { Habit } from "@/lib/types";
import Icon from "@/components/common/Icon";
import ConfirmBtn from "@/components/common/ConfirmBtn";
import SheetFrame from "@/components/layout/SheetFrame";

const EMPTY: number[] = [];

interface RowProps {
  b: Habit; days: number[]; y: number; m: number; n: number; w0: number; open: boolean;
  onName: (id: string, v: string) => void;
  onMove: (id: string, dir: number) => void;
  onDelete: (id: string) => void;
  onDays: (id: string, el: HTMLElement) => void;
  onToggle: (id: string, d: number, on: boolean) => void;
}

const HabitRow = memo(function HabitRow({ b, days, y, m, n, w0, open, onName, onMove, onDelete, onDays, onToggle }: RowProps) {
  let t = 0, c = 0;
  const cells = [];
  for (let d = 1; d <= n; d++) {
    const w = (w0 + d - 1) % 7;
    if (!ok(b, m, d, y)) { cells.push(<td key={d} className="na" />); continue; }
    t++;
    const on = days.includes(d);
    if (on) c++;
    cells.push(
      <td key={d} className={w === 5 ? "f" : ""}>
        <input type="checkbox" checked={on} onChange={(e) => onToggle(b.id, d, e.target.checked)} aria-label={`${b.n} ${d}`} />
      </td>
    );
  }
  return (
    <tr>
      <td className="name">
        <div className="fl">
          <input data-id={b.id} value={b.n} onChange={(e) => onName(b.id, e.target.value)} aria-label="অভ্যাসের নাম" />
          <span className={"ed" + (open ? " open" : "")}>
            <button type="button" onClick={() => onMove(b.id, -1)} aria-label="ওপরে"><Icon name="arrow-up" /></button>
            <button type="button" onClick={() => onMove(b.id, 1)} aria-label="নিচে"><Icon name="arrow-down" /></button>
            <button type="button" className={b.dw && b.dw.length ? "on" : ""} title="কোন কোন দিন করতে হবে" onClick={(e) => onDays(b.id, e.currentTarget)}>
              {dlab(b)}
            </button>
            <ConfirmBtn aria-label="মুছুন" onConfirm={() => onDelete(b.id)}><Icon name="x" /></ConfirmBtn>
          </span>
        </div>
      </td>
      {cells}
      <td className="tot">{c}/{t}</td>
    </tr>
  );
});

export default function HabitSheet({ y, m }: { y: number; m: number }) {
  const P = usePlanner();
  const ui = useUi();
  const { cfg, updCats, updMonth } = P;
  const S = P.st(y, m);
  const cats = P.cats(y, m);
  const n = dim(y, m);
  const w0 = fdw(y, m);
  const popup = ui.popup;

  const shown = cats
    .map((c, ci) => ({ c, ci, hs: c.h.filter((b) => vis(b, y, m)) }))
    .filter((x) => !(x.c.h.length && !x.hs.length));

  const L0 = Math.max(8, S.nl || 0, S.t.length);
  const L = L0 + (L0 % 2);
  const fitKey = [y, m, L, shown.map((x) => x.ci + ":" + x.hs.map((b) => b.id).join(".")).join("|")].join("/");

  const onName = useCallback((id: string, v: string) => updCats(y, m, (L) => { L.forEach((c) => c.h.forEach((b) => { if (b.id === id) b.n = v; })); }), [updCats, y, m]);
  const onMove = useCallback((id: string, dir: number) => updCats(y, m, (L) => { L.forEach((c) => { const i = c.h.findIndex((x) => x.id === id); if (i >= 0) mv(c.h, i, i + dir); }); }), [updCats, y, m]);
  const onDelete = useCallback((id: string) => updCats(y, m, (L) => { L.forEach((c) => { c.h = c.h.filter((x) => x.id !== id); }); }), [updCats, y, m]);
  const onDays = useCallback((id: string, el: HTMLElement) => ui.togglePopup("day", el, { m, id }), [ui.togglePopup, m]); // eslint-disable-line react-hooks/exhaustive-deps
  const onToggle = useCallback((id: string, d: number, on: boolean) => P.setHabitDay(y, m, id, d, on), [P.setHabitDay, y, m]); // eslint-disable-line react-hooks/exhaustive-deps

  const addHabit = (ci: number) => {
    const id = P.newId();
    updCats(y, m, (L) => { L[ci].h.push({ id, n: "নতুন অভ্যাস", dw: [] }); });
    ui.focus(`.sheet[data-m="${m}"][data-p="h"] input[data-id="${id}"]`);
  };
  const addCat = () => {
    const idx = cats.length;
    updCats(y, m, (L) => { L.push({ n: "নতুন ক্যাটাগরি", h: [] }); });
    ui.focus(`.sheet[data-m="${m}"][data-p="h"] input[data-ci="${idx}"]`);
  };

  return (
    <SheetFrame p="h" m={m} fitKey={fitKey}>
      <div className="hd">
        <input className="ht" value={cfg.title} onChange={(e) => P.updCfg((d) => { d.title = e.target.value; })} aria-label="শিরোনাম" />
        <button type="button" className={"tm sc " + (S.cats ? "cu" : "")} onClick={(e) => ui.togglePopup("scope", e.currentTarget, { m })}>
          <Icon name="calendar-cog" />{S.cats ? "আলাদা তালিকা" : "সাধারণ তালিকা"}
        </button>
        <button type="button" className="tm sc" onClick={(e) => ui.togglePopup("defs", e.currentTarget, { m })}>
          <Icon name="list-plus" />ডিফল্ট
        </button>
        <button type="button" className="tm sc" onClick={addCat}><Icon name="plus" />ক্যাটাগরি</button>
        <div className="m">{MB[m]} {y}</div>
      </div>
      <div className="note">
        <b>নিয়ত / মাসিক লক্ষ্য:</b>
        <input className="nt" value={S.nt || ""} onChange={(e) => updMonth(y, m, (d) => { d.nt = e.target.value; })} aria-label="মাসিক লক্ষ্য" />
      </div>
      <table className="tb">
        <colgroup>
          <col style={{ width: "50mm" }} />
          {Array.from({ length: n }, (_, i) => <col key={i} />)}
          <col style={{ width: "8mm" }} />
        </colgroup>
        <tbody>
          <tr>
            <th>অভ্যাস</th>
            {Array.from({ length: n }, (_, i) => {
              const d = i + 1, w = (w0 + d - 1) % 7;
              return <th key={d} className={w === 5 ? "f" : ""}>{d}<small>{WD[w]}</small></th>;
            })}
            <th>মোট</th>
          </tr>
          {shown.map(({ c, ci, hs }) => (
            <Fragment key={"c" + ci}>
            <tr className="cat">
              <td colSpan={n + 2}>
                <div className="fl">
                  <input data-ci={ci} value={c.n} onChange={(e) => updCats(y, m, (L) => { L[ci].n = e.target.value; })} aria-label="ক্যাটাগরি" />
                  <span className="ed">
                    <button type="button" onClick={() => addHabit(ci)}><Icon name="plus" />অভ্যাস</button>
                    <button type="button" aria-label="ওপরে" onClick={() => updCats(y, m, (L) => { mv(L, ci, ci - 1); })}><Icon name="arrow-up" /></button>
                    <button type="button" aria-label="নিচে" onClick={() => updCats(y, m, (L) => { mv(L, ci, ci + 1); })}><Icon name="arrow-down" /></button>
                    <ConfirmBtn aria-label="মুছুন" onConfirm={() => updCats(y, m, (L) => { L.splice(ci, 1); })}><Icon name="x" /></ConfirmBtn>
                  </span>
                </div>
              </td>
            </tr>
            {hs.map((b) => (
              <HabitRow
                key={b.id} b={b} days={S.c[b.id] || EMPTY} y={y} m={m} n={n} w0={w0}
                open={!!popup && popup.kind === "day" && popup.m === m && popup.id === b.id}
                onName={onName} onMove={onMove} onDelete={onDelete} onDays={onDays} onToggle={onToggle}
              />
            ))}
            </Fragment>
          ))}
        </tbody>
      </table>
      <div className="tk">
        <h2>
          <span>কাজের তালিকা</span>
          <button type="button" className="tm" onClick={() => updMonth(y, m, (d) => { d.nl = Math.max(8, d.nl || 0, d.t.length) + 2; })}>
            <Icon name="plus" />আরও লাইন
          </button>
        </h2>
        <ul>
          {Array.from({ length: L }, (_, i) => {
            const x = S.t[i] || { t: "", d: false };
            const set = (fn: (t: { t: string; d: boolean }) => void) =>
              updMonth(y, m, (d) => { while (d.t.length <= i) d.t.push({ t: "", d: false }); fn(d.t[i]); });
            return (
              <li key={i}>
                <input type="checkbox" checked={x.d} onChange={(e) => set((t) => { t.d = e.target.checked; })} aria-label="সম্পন্ন" />
                <input type="text" value={x.t} onChange={(e) => set((t) => { t.t = e.target.value; })} aria-label="কাজ" />
              </li>
            );
          })}
        </ul>
      </div>
    </SheetFrame>
  );
}

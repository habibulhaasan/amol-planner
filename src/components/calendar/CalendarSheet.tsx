"use client";
import { memo } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { useMultiDate } from "@/hooks/useMultiDate";
import { DF, MB } from "@/lib/constants";
import { fIso, fmtTimeBn, dim, fdw, iso, sortCalTasks, uid } from "@/lib/utils";
import type { CalTask } from "@/lib/types";
import Icon from "@/components/common/Icon";
import Editable from "@/components/common/Editable";
import SheetFrame from "@/components/layout/SheetFrame";

interface ItemProps {
  t: CalTask; y: number; m: number; day: number;
  onToggle: (u: string, on: boolean) => void;
  onText: (u: string, v: string) => void;
  onTime: (u: string, tm: string) => void;
  onEnter: (u: string) => void;
  onRemove: (u: string) => void;
  onCopy: (text: string) => void;
}

const CalItem = memo(function CalItem({ t, onToggle, onText, onTime, onEnter, onRemove, onCopy }: ItemProps) {
  return (
    <div className="ci">
      <input type="checkbox" checked={t.d} onChange={(e) => onToggle(t.u, e.target.checked)} aria-label="সম্পন্ন" />
      <span className="cib">
        {t.tm && <span className="citm">{fmtTimeBn(t.tm)}</span>}
        <Editable
          className="ctx" data-ct={t.u} value={t.t}
          onChange={(v) => onText(t.u, v)} onEnter={() => onEnter(t.u)} onEmptyBlur={() => onRemove(t.u)}
        />
      </span>
      <input
        type="time"
        className="tm ctm"
        value={t.tm || ""}
        aria-label="সময় নির্ধারণ"
        title="সময় নির্ধারণ"
        onChange={(e) => onTime(t.u, e.target.value)}
      />
      <button type="button" className="tm x cp" aria-label="অন্য তারিখেও যোগ করুন" title="অন্য তারিখেও যোগ করুন" onClick={() => onCopy(t.t.trim())}>
        <Icon name="copy-plus" />
      </button>
      <button type="button" className="tm x" aria-label="মুছুন" onClick={() => onRemove(t.u)}><Icon name="x" /></button>
    </div>
  );
});

export default function CalendarSheet({ y, m }: { y: number; m: number }) {
  const P = usePlanner();
  const ui = useUi();
  const md = useMultiDate();
  const { cfg } = P;
  const C = P.cst(y, m);
  const n = dim(y, m);
  const off = (fdw(y, m) - cfg.ws + 7) % 7;
  const rows = Math.ceil((off + n) / 7);
  const todayIso = fIso(new Date());

  const fitKey = [y, m, rows, cfg.ws, Object.keys(C.d).map((d) => d + ":" + C.d[d].length + ":" + C.d[d].reduce((a, x) => a + x.t.length + (x.tm ? 6 : 0), 0)).join(",")].join("/");

  const edit = (day: number, fn: (arr: CalTask[]) => void) => P.updCal(y, m, (c) => { fn(c.d[day] || (c.d[day] = [])); });

  const addTask = (day: number) => {
    const u = uid();
    edit(day, (a) => { a.push({ u, t: "", d: false }); });
    ui.focus(`.sheet[data-m="${m}"][data-p="c"] [data-ct="${u}"]`);
  };

  return (
    <SheetFrame p="c" m={m} fitKey={fitKey}>
      <div className="hd">
        <input className="ct" value={cfg.ctitle} onChange={(e) => P.updCfg((d) => { d.ctitle = e.target.value; })} aria-label="শিরোনাম" />
        <button type="button" className={"tm sc " + (ui.MD.on ? "cu" : "")} onClick={md.toggleMode}>
          <Icon name="calendar-plus" />বহু তারিখে কাজ
        </button>
        <div className="m">{MB[m]} {y}</div>
      </div>
      <div className="note">
        <b>এই মাসের লক্ষ্য / নোট:</b>
        <input className="nt" value={C.nt || ""} onChange={(e) => P.updCal(y, m, (d) => { d.nt = e.target.value; })} aria-label="নোট" />
      </div>
      <div className="cal" style={{ gridTemplateRows: `6mm repeat(${rows},minmax(0,1fr))` }}>
        {Array.from({ length: 7 }, (_, k) => <div key={"w" + k} className="wh">{DF[(cfg.ws + k) % 7]}</div>)}
        {Array.from({ length: rows * 7 }, (_, i) => {
          const day = i - off + 1;
          if (day < 1 || day > n) return <div key={"o" + i} className="cd out" />;
          const w = (cfg.ws + (i % 7)) % 7;
          const dIso = iso(y, m, day);
          const isToday = dIso === todayIso;
          const sel = ui.MD.on && ui.MD.sel.has(dIso);
          return (
            <div
              key={day} data-day={day}
              className={"cd" + (w === 5 ? " f" : "") + (isToday ? " today" : "") + (sel ? " sel" : "")}
              onClick={(e) => {
                if (ui.MD.on && !(e.target as HTMLElement).closest("button,input,[contenteditable]")) md.togDay(m, day);
              }}
            >
              <span className="dn">{day}</span>
              <button type="button" className="tm cadd" aria-label="কাজ যোগ" onClick={() => addTask(day)}><Icon name="plus" /></button>
              {sortCalTasks(C.d[day] || []).map((t) => (
                <CalItem
                  key={t.u} t={t} y={y} m={m} day={day}
                  onToggle={(u, on) => edit(day, (a) => { const x = a.find((q) => q.u === u); if (x) x.d = on; })}
                  onText={(u, v) => edit(day, (a) => { const x = a.find((q) => q.u === u); if (x) x.t = v; })}
                  onTime={(u, tm) => edit(day, (a) => {
                    const x = a.find((q) => q.u === u);
                    if (!x) return;
                    if (tm) { x.tm = tm; x.ntf = true; }
                    else { delete x.tm; delete x.ntf; }
                  })}
                  onEnter={(u) => {
                    const nu = uid();
                    edit(day, (a) => { const i2 = a.findIndex((q) => q.u === u); a.splice(i2 + 1, 0, { u: nu, t: "", d: false }); });
                    ui.focus(`.sheet[data-m="${m}"][data-p="c"] [data-ct="${nu}"]`);
                  }}
                  onRemove={(u) => edit(day, (a) => { const i2 = a.findIndex((q) => q.u === u); if (i2 >= 0) a.splice(i2, 1); })}
                  onCopy={md.startCopy}
                />
              ))}
            </div>
          );
        })}
      </div>
    </SheetFrame>
  );
}

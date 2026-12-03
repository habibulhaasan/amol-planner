"use client";
import { useEffect, useState } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { DF, MB, MSH } from "@/lib/constants";
import { fIso, fmtTimeBn, greet, iso, ok, pIso, sortCalTasks, uid } from "@/lib/utils";
import type { CalTask, Habit } from "@/lib/types";
import Icon from "@/components/common/Icon";
import Editable from "@/components/common/Editable";

interface Day {
  y: number; m: number; d: number; w: number;
  map: Record<string, Habit>;
  tasks: CalTask[];
  tot: number;
  done: number;
}
interface Group { n: string; ids: string[]; hs: Record<string, Habit> }

const Ring = ({ p }: { p: number }) => (
  <svg className="ring" viewBox="0 0 100 100" role="img" aria-label={p + "%"}>
    <circle className="bg" cx="50" cy="50" r="42" />
    <circle className="fg" cx="50" cy="50" r="42" transform="rotate(-90 50 50)" strokeDasharray={`${(p * 2.639).toFixed(1)} 263.9`} />
    <text x="50" y="50">{p}%</text>
  </svg>
);

function ScheduleSelect({ w, value, onChange, id }: { w: number; value: string; onChange: (v: string) => void; id?: string }) {
  return (
    <select className="sch" id={id} aria-label="কখন করতে হবে" value={value} onChange={(e) => onChange(e.target.value)}>
      <option value="all">প্রতিদিন</option>
      <option value="date">শুধু এই তারিখ</option>
      <option value="wd">প্রতি {DF[w]}</option>
    </select>
  );
}

/** Calendar tasks of one day: editable rows + "add" input with optional time. */
function TaskItems({ y, m, d, tasks, placeholder, grid = false }: { y: number; m: number; d: number; tasks: CalTask[]; placeholder: string; grid?: boolean }) {
  const P = usePlanner();
  const ui = useUi();
  const [text, setText] = useState("");
  const [tm, setTm] = useState("");
  const edit = (fn: (a: CalTask[]) => void) => P.updCal(y, m, (c) => { fn(c.d[d] || (c.d[d] = [])); });
  const remove = (u: string) => edit((a) => { const i = a.findIndex((q) => q.u === u); if (i >= 0) a.splice(i, 1); });
  const sorted = sortCalTasks(tasks);
  const submit = () => {
    const v = text.trim();
    if (!v) return;
    edit((a) => { a.push(tm ? { u: uid(), t: v, d: false, tm, ntf: true } : { u: uid(), t: v, d: false }); });
    setText("");
    setTm("");
  };
  return (
    <>
      <div className={grid ? "dtk-grid" : "dtk-col"}>
        {sorted.map((t) => (
          <div className={"dtk" + (t.d ? " on" : "")} key={t.u}>
            <input type="checkbox" checked={t.d} aria-label="সম্পন্ন" onChange={(e) => edit((a) => { const x = a.find((q) => q.u === t.u); if (x) x.d = e.target.checked; })} />
            <div className="dtk-body">
              <Editable
                data-dt={t.u} value={t.t}
                onChange={(v) => edit((a) => { const x = a.find((q) => q.u === t.u); if (x) x.t = v; })}
                onEnter={() => {
                  const nu = uid();
                  edit((a) => { const i = a.findIndex((q) => q.u === t.u); a.splice(i + 1, 0, { u: nu, t: "", d: false }); });
                  ui.focus(`[data-dt="${nu}"]`);
                }}
                onEmptyBlur={() => remove(t.u)}
              />
              {t.tm && <span className="tm-pill">{fmtTimeBn(t.tm)}</span>}
            </div>
            <input
              type="time"
              className="dtk-tm"
              value={t.tm || ""}
              aria-label="সময়"
              title="সময় নির্ধারণ"
              onChange={(e) => edit((a) => {
                const x = a.find((q) => q.u === t.u);
                if (!x) return;
                if (e.target.value) { x.tm = e.target.value; x.ntf = true; }
                else { delete x.tm; delete x.ntf; }
              })}
            />
            <button type="button" className="x" aria-label="মুছুন" onClick={() => remove(t.u)}><Icon name="x" /></button>
          </div>
        ))}
      </div>
      <div className="addt-row">
        <input
          type="text" className="addt" placeholder={placeholder} value={text}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => {
            if (e.key !== "Enter") return;
            e.preventDefault();
            submit();
          }}
        />
        {grid && (
          <input
            type="time"
            className="addt-tm"
            value={tm}
            aria-label="কাজের সময় (ঐচ্ছিক)"
            title="সময় নির্ধারণ (ঐচ্ছিক)"
            onChange={(e) => setTm(e.target.value)}
          />
        )}
      </div>
    </>
  );
}

function AddHabitRow({ w, onAdd }: { w: number; onAdd: (name: string, mode: string) => boolean }) {
  const [text, setText] = useState("");
  const [mode, setMode] = useState("all");
  return (
    <div className="addrow">
      <input
        type="text" className="addh" placeholder="অভ্যাস যোগ করুন, Enter চাপুন" aria-label="নতুন অভ্যাস" value={text}
        onChange={(e) => setText(e.target.value)}
        onKeyDown={(e) => {
          if (e.key !== "Enter") return;
          e.preventDefault();
          if (onAdd(text, mode)) setText("");
        }}
      />
      <ScheduleSelect w={w} value={mode} onChange={setMode} />
    </div>
  );
}

function NewCatCard({ w, onAdd }: { w: number; onAdd: (cat: string, name: string, mode: string) => void }) {
  const ui = useUi();
  const [cn, setCn] = useState("");
  const [nh, setNh] = useState("");
  const [mode, setMode] = useState("all");
  const submit = () => {
    if (!cn.trim()) { ui.msg("ক্যাটাগরির নাম লিখুন"); ui.focus("#ncn"); return; }
    if (!nh.trim()) { ui.msg("প্রথম অভ্যাসের নাম লিখুন"); ui.focus("#nhn"); return; }
    onAdd(cn, nh, mode);
    setCn(""); setNh("");
    ui.msg("ক্যাটাগরি ও অভ্যাস যোগ হয়েছে");
  };
  const key = (e: React.KeyboardEvent) => { if (e.key === "Enter") { e.preventDefault(); submit(); } };
  return (
    <section className="cc wide">
      <header><h3><Icon name="plus" />নতুন ক্যাটাগরি</h3></header>
      <div className="nrow">
        <input type="text" id="ncn" placeholder="ক্যাটাগরির নাম (যেমন: তাহাজ্জুদ)" aria-label="ক্যাটাগরির নাম" value={cn} onChange={(e) => setCn(e.target.value)} onKeyDown={key} />
        <input type="text" id="nhn" placeholder="প্রথম অভ্যাস" aria-label="প্রথম অভ্যাস" value={nh} onChange={(e) => setNh(e.target.value)} onKeyDown={key} />
        <ScheduleSelect id="nsc" w={w} value={mode} onChange={setMode} />
        <button className="ib pri" type="button" onClick={submit}>যোগ করুন</button>
      </div>
    </section>
  );
}

export default function DailyView() {
  const P = usePlanner();
  const ui = useUi();
  const { cfg } = P;
  const n = cfg.dn || 1;
  const todayS = fIso(new Date());
  const start = ui.dailyStart;
  const s0 = pIso(start);

  // ---- days + groups (current date at left, previous days to the right) ----
  const days: Day[] = [];
  for (let i = 0; i < n; i++) {
    const t = new Date(s0);
    t.setDate(s0.getDate() - i);
    const y = t.getFullYear(), m = t.getMonth(), d = t.getDate();
    const map: Record<string, Habit> = {};
    P.cats(y, m).forEach((c) => c.h.forEach((b) => { map[b.id] = b; }));
    days.push({ y, m, d, w: t.getDay(), map, tasks: P.cst(y, m).d[d] || [], tot: 0, done: 0 });
  }
  const groups: Group[] = [];
  const gm: Record<string, Group> = {};
  days.forEach((x) => P.cats(x.y, x.m).forEach((c) => {
    let g = gm[c.n];
    if (!g) { g = gm[c.n] = { n: c.n, ids: [], hs: {} }; groups.push(g); }
    c.h.forEach((b) => { if (!g.hs[b.id]) { g.hs[b.id] = b; g.ids.push(b.id); } });
  }));
  days.forEach((x) => {
    const S = P.st(x.y, x.m);
    x.tot = x.tasks.length;
    x.done = x.tasks.filter((t) => t.d).length;
    groups.forEach((g) => g.ids.forEach((id) => {
      const b = x.map[id];
      if (b && ok(b, x.m, x.d, x.y)) { x.tot++; if ((S.c[id] || []).includes(x.d)) x.done++; }
    }));
  });
  const x0 = days[0];
  const T = days.reduce((a, x) => a + x.tot, 0);
  const K = days.reduce((a, x) => a + x.done, 0);
  const pc = T ? Math.round((K / T) * 100) : 0;
  const isToday = n === 1 && iso(x0.y, x0.m, x0.d) === todayS;
  const last = days[n - 1];
  const title = n > 1 ? `${last.d} ${MB[last.m]} – ${x0.d} ${MB[x0.m]} ${x0.y}` : `${DF[x0.w]}, ${x0.d} ${MB[x0.m]} ${x0.y}`;
  const sub = !T ? "এই সময়ে কোনো কাজ বা অভ্যাস নির্ধারিত নেই" : pc === 100 ? "মাশাআল্লাহ! সব সম্পন্ন হয়েছে" : `${K}/${T} সম্পন্ন · আরও ${T - K}টি বাকি`;

  const dstat = (y: number, m: number, d: number) => {
    const S = P.st(y, m);
    let t = 0, k = 0;
    (P.cst(y, m).d[d] || []).forEach((x) => { t++; if (x.d) k++; });
    P.cats(y, m).forEach((c) => c.h.forEach((b) => { if (ok(b, m, d, y)) { t++; if ((S.c[b.id] || []).includes(d)) k++; } }));
    return t ? k / t : 0;
  };

  // ---- actions -------------------------------------------------------------
  const shift = (k: number) => { const t = pIso(ui.dailyStart); t.setDate(t.getDate() + k); ui.setDailyStart(fIso(t)); };

  useEffect(() => {
    const h = (e: KeyboardEvent) => {
      if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
      const t = e.target as HTMLElement;
      if (t.isContentEditable || /INPUT|TEXTAREA|SELECT/.test(t.tagName)) return;
      shift(e.key === "ArrowLeft" ? -1 : 1);
    };
    document.addEventListener("keydown", h);
    return () => document.removeEventListener("keydown", h);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ui.dailyStart]);

  const addHabitDay = (cn: string, nm: string, mode: string) => {
    nm = nm.trim(); cn = cn.trim();
    if (!nm || !cn) return false;
    const id = P.newId();
    const h: Habit = { id, n: nm, dw: mode === "wd" ? [x0.w] : [] };
    if (mode === "date") h.dates = [iso(x0.y, x0.m, x0.d)];
    P.updCats(x0.y, x0.m, (L) => {
      let c = L.find((q) => q.n === cn);
      if (!c) { c = { n: cn, h: [] }; L.push(c); }
      c.h.push(h);
    });
    ui.msg("অভ্যাস যোগ হয়েছে");
    return true;
  };

  const catAll = (gi: number) => {
    const S = P.st(x0.y, x0.m);
    const ids = groups[gi].ids.filter((id) => { const q = x0.map[id]; return q && ok(q, x0.m, x0.d, x0.y); });
    const all = ids.every((id) => (S.c[id] || []).includes(x0.d));
    P.updMonth(x0.y, x0.m, (s) => {
      ids.forEach((id) => {
        const a = s.c[id] || [];
        s.c[id] = all ? a.filter((v) => v !== x0.d) : Array.from(new Set([...a, x0.d]));
      });
    });
  };

  const toggleHabit = (x: Day, id: string, on: boolean) => P.setHabitDay(x.y, x.m, id, x.d, on);
  const isOn = (x: Day, id: string) => (P.st(x.y, x.m).c[id] || []).includes(x.d);

  const calNote = P.cst(x0.y, x0.m).nt?.trim();
  const x0TasksDone = x0.tasks.filter((t) => t.d).length;
  const x0Iso = iso(x0.y, x0.m, x0.d);
  const nearbyTasks: { y: number; m: number; d: number; dateIso: string; task: CalTask }[] = [];
  if (n === 1) {
    for (let i = -7; i <= 14; i++) {
      if (i === 0) continue;
      const t = new Date(s0);
      t.setDate(s0.getDate() + i);
      const yy = t.getFullYear(), mm = t.getMonth(), dd = t.getDate();
      const dIso = iso(yy, mm, dd);
      (P.cst(yy, mm).d[dd] || []).forEach((task) => {
        if (!task.d && task.t.trim()) nearbyTasks.push({ y: yy, m: mm, d: dd, dateIso: dIso, task });
      });
    }
  }

  // ---- render --------------------------------------------------------------
  return (
    <div className="dv">
      <div className="dtb">
        <div className="grp">
          {n > 1 && <button className="ib" type="button" aria-label={`আগের ${n} দিন`} onClick={() => shift(-n)}><Icon name="chevrons-left" /></button>}
          <button className="ib" type="button" aria-label="আগের দিন" onClick={() => shift(-1)}><Icon name="chevron-left" /></button>
          <input className="ib" type="date" id="dd" value={start} aria-label="তারিখ" onChange={(e) => { if (e.target.value) ui.setDailyStart(e.target.value); }} />
          <button className="ib" type="button" aria-label="পরের দিন" onClick={() => shift(1)}><Icon name="chevron-right" /></button>
          {n > 1 && <button className="ib" type="button" aria-label={`পরের ${n} দিন`} onClick={() => shift(n)}><Icon name="chevrons-right" /></button>}
          <button className="ib" type="button" onClick={() => ui.setDailyStart(fIso(new Date()))}>আজ</button>
        </div>
        <div className="seg">
          {[1, 3, 7, 14].map((k) => (
            <button key={k} type="button" className={n === k ? "on" : ""} onClick={() => P.updCfg((d) => { d.dn = k; })}>{k} দিন</button>
          ))}
        </div>
      </div>

      <div className="strip">
        {Array.from({ length: 7 }, (_, j) => {
          const i = -j;
          const t = new Date(s0);
          t.setDate(s0.getDate() + i);
          const is = fIso(t);
          return (
            <button key={j} type="button" className={`pl ${j < n ? "on" : ""} ${is === todayS ? "td" : ""}`} onClick={() => ui.setDailyStart(is)}>
              <small>{DF[t.getDay()]}</small>
              <b>{t.getDate()}</b>
              <i><s style={{ width: Math.round(dstat(t.getFullYear(), t.getMonth(), t.getDate()) * 100) + "%" }} /></i>
            </button>
          );
        })}
      </div>

      <div className="hero">
        <div>
          <small>{isToday ? greet() : n > 1 ? "নির্বাচিত সময়" : "এই দিনের হিসাব"}</small>
          <h1>{title}</h1>
          <p>{sub}</p>
        </div>
        <Ring p={pc} />
      </div>

      {n === 1 ? (
        <div className="cgrid">
          <section className="cc wide tcx">
            <header>
              <h3><Icon name="calendar-days" />ক্যালেন্ডারের কাজ</h3>
              <span className="cnt">{x0TasksDone}/{x0.tasks.length}</span>
              <button className="ib sm" type="button" title="ক্যালেন্ডার খুলুন" onClick={() => { ui.setY(x0.y); ui.setM(x0.m); ui.setPg("c"); }}>
                <Icon name="calendar-days" /><span>ক্যালেন্ডার</span>
              </button>
              <button className="ib sm" type="button" title="কাজের ইতিহাস" onClick={() => ui.setPg("t")}>
                <Icon name="history" /><span>ইতিহাস</span>
              </button>
            </header>
            <div className="mini"><i style={{ width: (x0.tasks.length ? Math.round((x0TasksDone / x0.tasks.length) * 100) : 0) + "%" }} /></div>
            {calNote && <p className="calnote"><b>মাসিক লক্ষ্য:</b> {calNote}</p>}
            <TaskItems y={x0.y} m={x0.m} d={x0.d} tasks={x0.tasks} placeholder="নতুন কাজ লিখে Enter চাপুন" grid />
            {nearbyTasks.length > 0 && (
              <div className="calrel">
                <div className="calrel-hd">
                  <span><Icon name="clock" />আসন্ন ও বাকি ক্যালেন্ডার কাজ ({nearbyTasks.length.toLocaleString("bn-BD")})</span>
                  <button type="button" className="llink" onClick={() => ui.setPg("t")}>সব ইতিহাস দেখুন</button>
                </div>
                <div className="calrel-list">
                  {nearbyTasks.slice(0, 8).map((item) => (
                    <div className="calrel-it" key={item.dateIso + "-" + item.task.u}>
                      <input
                        type="checkbox"
                        checked={item.task.d}
                        aria-label={item.task.t}
                        onChange={(e) => P.updCal(item.y, item.m, (c) => {
                          const x = (c.d[item.d] || []).find((q) => q.u === item.task.u);
                          if (x) x.d = e.target.checked;
                        })}
                      />
                      <span className="calrel-txt">
                        {item.task.t}
                        {item.task.tm && <span className="tm-pill">{fmtTimeBn(item.task.tm)}</span>}
                      </span>
                      <button
                        type="button"
                        className={"calrel-dt" + (item.dateIso < x0Iso ? " past" : "")}
                        title="এই তারিখে যান"
                        onClick={() => ui.setDailyStart(item.dateIso)}
                      >
                        {item.d.toLocaleString("bn-BD")} {MSH[item.m]}
                      </button>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </section>
          {groups.map((g, gi) => {
            const ids = g.ids.filter((id) => { const b = x0.map[id]; return b && ok(b, x0.m, x0.d, x0.y); });
            if (!ids.length) return null;
            const dn = ids.filter((id) => isOn(x0, id)).length;
            return (
              <section className="cc" key={g.n}>
                <header>
                  <h3>{g.n}</h3>
                  <span className="cnt">{dn}/{ids.length}</span>
                  <button className="ib sm" type="button" title="সব টিক / আনটিক" aria-label="সব টিক" onClick={() => catAll(gi)}><Icon name="check-check" /></button>
                </header>
                <div className="mini"><i style={{ width: Math.round((dn / ids.length) * 100) + "%" }} /></div>
                {ids.map((id) => {
                  const on = isOn(x0, id);
                  return (
                    <label className={"hrow " + (on ? "on" : "")} key={id}>
                      <input type="checkbox" checked={on} onChange={(e) => toggleHabit(x0, id, e.target.checked)} />
                      <span>{g.hs[id].n}</span>
                    </label>
                  );
                })}
                <AddHabitRow w={x0.w} onAdd={(name, mode) => addHabitDay(g.n, name, mode)} />
              </section>
            );
          })}
          <NewCatCard w={x0.w} onAdd={(c, nm, mode) => addHabitDay(c, nm, mode)} />
        </div>
      ) : (
        <>
          <div className="dwrap">
            <table className="dt">
              <colgroup>
                <col style={{ width: 150 }} />
                {days.map((_, i) => <col key={i} style={{ minWidth: 185 }} />)}
              </colgroup>
              <tbody>
                <tr>
                  <th className="nm">দিন</th>
                  {days.map((x) => {
                    const p = x.tot ? Math.round((x.done / x.tot) * 100) : 0;
                    return (
                      <th key={iso(x.y, x.m, x.d)} className={`${iso(x.y, x.m, x.d) === todayS ? "today" : ""} ${x.w === 5 ? "fri" : ""}`}>
                        {DF[x.w]}<b>{x.d}</b>{MB[x.m]}
                        <div className="dpr"><i style={{ width: p + "%" }} /></div>
                        <small>{x.done}/{x.tot}</small>
                      </th>
                    );
                  })}
                </tr>
                <tr>
                  <td className="nm"><b><Icon name="calendar-days" />ক্যালেন্ডারের কাজ</b><br /><small>ক্যালেন্ডার থেকে</small></td>
                  {days.map((x) => (
                    <td key={iso(x.y, x.m, x.d)} className={`tc tcx ${x.w === 5 ? "fri" : ""}`}>
                      <TaskItems y={x.y} m={x.m} d={x.d} tasks={x.tasks} placeholder="কাজ লিখে Enter চাপুন" />
                    </td>
                  ))}
                </tr>
                {(() => {
                  let shown = 0;
                  const out = groups.map((g) => {
                    const rows = g.ids.filter((id) => days.some((x) => { const b = x.map[id]; return b && ok(b, x.m, x.d, x.y); }));
                    if (!rows.length) return null;
                    shown += rows.length;
                    return [
                      <tr className="g" key={"g" + g.n}><td colSpan={n + 1}>{g.n}</td></tr>,
                      ...rows.map((id) => (
                        <tr key={id}>
                          <td className="nm">{g.hs[id].n}</td>
                          {days.map((x) => {
                            const b = x.map[id];
                            const k = iso(x.y, x.m, x.d);
                            return b && ok(b, x.m, x.d, x.y) ? (
                              <td key={k} className={x.w === 5 ? "fri" : ""}>
                                <input type="checkbox" checked={isOn(x, id)} aria-label={g.hs[id].n} onChange={(e) => toggleHabit(x, id, e.target.checked)} />
                              </td>
                            ) : <td key={k} className="na" />;
                          })}
                        </tr>
                      )),
                    ];
                  });
                  return (
                    <>
                      {out}
                      {!shown && <tr><td className="nm" colSpan={n + 1} style={{ textAlign: "center", color: "var(--mute)" }}>এই দিনগুলোতে কোনো অভ্যাস নির্ধারিত নেই।</td></tr>}
                    </>
                  );
                })()}
              </tbody>
            </table>
          </div>
          <div className="cgrid" style={{ marginTop: 14 }}>
            <NewCatCard w={x0.w} onAdd={(c, nm, mode) => addHabitDay(c, nm, mode)} />
          </div>
        </>
      )}
    </div>
  );
}

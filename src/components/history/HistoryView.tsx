"use client";
import { useMemo, useState } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { DF, MB } from "@/lib/constants";
import { fIso, fmtTimeBn, iso, sortCalTasks } from "@/lib/utils";
import type { CalTask } from "@/lib/types";
import Icon from "@/components/common/Icon";
import Editable from "@/components/common/Editable";
import ConfirmBtn from "@/components/common/ConfirmBtn";

interface TimelineDay {
  y: number;
  m: number;
  d: number;
  dateIso: string;
  w: number;
  tasks: CalTask[];
  allDone: boolean;
  totalDay: number;
  doneDay: number;
}

interface MonthGroup {
  key: string;
  label: string;
  note: string;
  done: number;
  total: number;
  days: TimelineDay[];
}

export default function HistoryView() {
  const P = usePlanner();
  const ui = useUi();
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState<"all" | "pending" | "done">("all");
  const [range, setRange] = useState<string>("all");
  const [order, setOrder] = useState<"today-first" | "desc" | "asc">("today-first");

  const todayDate = useMemo(() => new Date(), []);
  const todayIso = fIso(todayDate);
  const yesterdayIso = useMemo(() => {
    const t = new Date(todayDate);
    t.setDate(t.getDate() - 1);
    return fIso(t);
  }, [todayDate]);
  const tomorrowIso = useMemo(() => {
    const t = new Date(todayDate);
    t.setDate(t.getDate() + 1);
    return fIso(t);
  }, [todayDate]);

  const { allDays, months, totalAll, doneAll } = useMemo(() => {
    const days: TimelineDay[] = [];
    const monthSet = new Map<string, { key: string; y: number; m: number; label: string }>();
    let total = 0;
    let done = 0;

    Object.entries(P.cal).forEach(([key, state]) => {
      const [y, m] = key.split("-").map(Number);
      if (Number.isNaN(y) || Number.isNaN(m) || m < 0 || m > 11) return;
      Object.entries(state.d || {}).forEach(([dayStr, arr]) => {
        const d = +dayStr;
        if (Number.isNaN(d) || d < 1 || d > 31) return;
        const tasks = (arr || []).filter((t) => t.t.trim().length > 0);
        if (!tasks.length) return;
        const doneDay = tasks.filter((t) => t.d).length;
        total += tasks.length;
        done += doneDay;
        monthSet.set(key, { key, y, m, label: `${MB[m]} ${y.toLocaleString("bn-BD", { useGrouping: false })}` });
        days.push({
          y, m, d,
          dateIso: iso(y, m, d),
          w: new Date(y, m, d).getDay(),
          tasks,
          allDone: doneDay === tasks.length,
          totalDay: tasks.length,
          doneDay,
        });
      });
    });

    const mList = Array.from(monthSet.values()).sort((a, b) => (b.y - a.y) || (b.m - a.m));
    return { allDays: days, months: mList, totalAll: total, doneAll: done };
  }, [P.cal]);

  const { groups, filteredTotal, filteredDone } = useMemo(() => {
    const q = query.trim().toLowerCase();
    const filtered: TimelineDay[] = [];
    let fTotal = 0;
    let fDone = 0;

    allDays.forEach((day) => {
      if (range === "past" && day.dateIso > todayIso) return;
      if (range === "upcoming" && day.dateIso <= todayIso) return;
      if (range !== "all" && range !== "past" && range !== "upcoming" && `${day.y}-${day.m}` !== range) return;

      const matched = day.tasks.filter((t) => {
        if (status === "pending" && t.d) return false;
        if (status === "done" && !t.d) return false;
        if (q && !t.t.toLowerCase().includes(q)) return false;
        return true;
      });
      if (!matched.length) return;

      const dCount = matched.filter((t) => t.d).length;
      fTotal += matched.length;
      fDone += dCount;
      filtered.push({ ...day, tasks: sortCalTasks(matched) });
    });

    filtered.sort((a, b) => {
      if (order === "desc") return b.dateIso.localeCompare(a.dateIso);
      if (order === "asc") return a.dateIso.localeCompare(b.dateIso);
      // "today-first": current date first, then upcoming (asc), then past (desc)
      const rank = (d: string) => (d === todayIso ? 0 : d > todayIso ? 1 : 2);
      const ra = rank(a.dateIso), rb = rank(b.dateIso);
      if (ra !== rb) return ra - rb;
      return ra === 1 ? a.dateIso.localeCompare(b.dateIso) : b.dateIso.localeCompare(a.dateIso);
    });

    // Group consecutive days of the same month so Today -> Upcoming -> Past order stays intact
    const grouped: MonthGroup[] = [];
    filtered.forEach((day) => {
      const mk = `${day.y}-${day.m}`;
      const last = grouped[grouped.length - 1];
      let g: MonthGroup;
      if (last && last.key.startsWith(mk + "#")) {
        g = last;
      } else {
        g = {
          key: `${mk}#${grouped.length}`,
          label: `${MB[day.m]} ${day.y.toLocaleString("bn-BD", { useGrouping: false })}`,
          note: (P.cst(day.y, day.m).nt || "").trim(),
          done: 0,
          total: 0,
          days: [],
        };
        grouped.push(g);
      }
      g.days.push(day);
      g.total += day.tasks.length;
      g.done += day.tasks.filter((t) => t.d).length;
    });

    return { groups: grouped, filteredTotal: fTotal, filteredDone: fDone };
  }, [allDays, query, status, range, order, todayIso, P]);

  const pct = filteredTotal ? Math.round((filteredDone / filteredTotal) * 100) : 0;
  const hasActiveFilter = query.trim() !== "" || status !== "all" || range !== "all";

  const toggleTask = (y: number, m: number, d: number, u: string, on: boolean) => {
    P.updCal(y, m, (c) => {
      const t = (c.d[d] || []).find((x) => x.u === u);
      if (t) t.d = on;
    });
  };
  const editTask = (y: number, m: number, d: number, u: string, text: string) => {
    P.updCal(y, m, (c) => {
      const t = (c.d[d] || []).find((x) => x.u === u);
      if (t) t.t = text;
    });
  };
  const setTaskTime = (y: number, m: number, d: number, u: string, tm: string) => {
    P.updCal(y, m, (c) => {
      const t = (c.d[d] || []).find((x) => x.u === u);
      if (!t) return;
      if (tm) { t.tm = tm; t.ntf = true; }
      else { delete t.tm; delete t.ntf; }
    });
  };
  const removeTask = (y: number, m: number, d: number, u: string) => {
    P.updCal(y, m, (c) => {
      const arr = c.d[d];
      if (!arr) return;
      const idx = arr.findIndex((x) => x.u === u);
      if (idx >= 0) arr.splice(idx, 1);
      if (!arr.length) delete c.d[d];
    });
  };

  const relLabel = (dateIso: string) => {
    if (dateIso === todayIso) return "আজ";
    if (dateIso === yesterdayIso) return "গতকাল";
    if (dateIso === tomorrowIso) return "আগামীকাল";
    return null;
  };

  return (
    <div className="hv">
      <div className="hero">
        <div>
          <small>টাইমলাইন</small>
          <h1>ক্যালেন্ডার কাজের ইতিহাস</h1>
          <p>
            {totalAll === 0
              ? "ক্যালেন্ডারে এখনো কোনো কাজ যোগ করা হয়নি"
              : hasActiveFilter
              ? `ফিল্টারে ${filteredTotal.toLocaleString("bn-BD")}টি কাজ · ${filteredDone.toLocaleString("bn-BD")}টি সম্পন্ন`
              : `মোট ${totalAll.toLocaleString("bn-BD")}টি কাজ · ${doneAll.toLocaleString("bn-BD")}টি সম্পন্ন · ${(totalAll - doneAll).toLocaleString("bn-BD")}টি বাকি`}
          </p>
        </div>
        <svg className="ring" viewBox="0 0 100 100" role="img" aria-label={pct + "%"}>
          <circle className="bg" cx="50" cy="50" r="42" />
          <circle className="fg" cx="50" cy="50" r="42" transform="rotate(-90 50 50)" strokeDasharray={`${(pct * 2.639).toFixed(1)} 263.9`} />
          <text x="50" y="50">{pct}%</text>
        </svg>
      </div>

      <div className="htb">
        <div className="hsearch">
          <Icon name="search" />
          <input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="কাজ খুঁজুন..."
            aria-label="ক্যালেন্ডার কাজ খুঁজুন"
          />
        </div>
        <div className="seg" role="group" aria-label="অবস্থা অনুযায়ী ফিল্টার">
          <button type="button" className={status === "all" ? "on" : ""} aria-pressed={status === "all"} onClick={() => setStatus("all")}>সব</button>
          <button type="button" className={status === "pending" ? "on" : ""} aria-pressed={status === "pending"} onClick={() => setStatus("pending")}>বাকি</button>
          <button type="button" className={status === "done" ? "on" : ""} aria-pressed={status === "done"} onClick={() => setStatus("done")}>সম্পন্ন</button>
        </div>
        <div className="hfilt">
          <select aria-label="সময়সীমা" value={range} onChange={(e) => setRange(e.target.value)}>
            <option value="all">সব সময়</option>
            <option value="past">আজ ও অতীত</option>
            <option value="upcoming">আসন্ন</option>
            {months.map((m) => (
              <option key={m.key} value={m.key}>{m.label}</option>
            ))}
          </select>
          <button
            type="button"
            className="ib"
            title="ক্রম পরিবর্তন করুন"
            onClick={() => setOrder((o) => (o === "today-first" ? "desc" : o === "desc" ? "asc" : "today-first"))}
          >
            <Icon name="arrow-up-down" />
            <span>{order === "today-first" ? "আজ ও আসন্ন" : order === "desc" ? "নতুন আগে" : "পুরোনো আগে"}</span>
          </button>
        </div>
      </div>

      {totalAll === 0 ? (
        <section className="cc tl-empty">
          <p>ক্যালেন্ডারে কাজ যোগ করলে এখানে তারিখ অনুযায়ী সম্পূর্ণ টাইমলাইন দেখা যাবে।</p>
          <div className="row" style={{ justifyContent: "center" }}>
            <button type="button" className="ib pri" onClick={() => ui.setPg("c")}>
              <Icon name="calendar-days" />ক্যালেন্ডারে যান
            </button>
            <button type="button" className="ib" onClick={() => ui.setPg("i")}>
              <Icon name="circle-plus" />নতুন কাজ যোগ করুন
            </button>
          </div>
        </section>
      ) : groups.length === 0 ? (
        <section className="cc tl-empty">
          <p>এই ফিল্টারে কোনো কাজ পাওয়া যায়নি।</p>
          <button type="button" className="ib" onClick={() => { setQuery(""); setStatus("all"); setRange("all"); }}>
            <Icon name="rotate-ccw" />ফিল্টার রিসেট করুন
          </button>
        </section>
      ) : (
        <div className="tl-groups">
          {groups.map((g) => (
            <section className="tl-month" key={g.key}>
              <header className="tl-mhd">
                <div>
                  <h2>{g.label}</h2>
                  {g.note && <p className="tl-mnote">{g.note}</p>}
                </div>
                <span className="cnt">{g.done.toLocaleString("bn-BD")}/{g.total.toLocaleString("bn-BD")} সম্পন্ন</span>
              </header>
              <ol className="tl">
                {g.days.map((day) => {
                  const isToday = day.dateIso === todayIso;
                  const rel = relLabel(day.dateIso);
                  return (
                    <li key={day.dateIso} className={"tl-item" + (isToday ? " today" : "") + (day.allDone ? " done" : "")}>
                      <div className="tl-rail" aria-hidden="true"><span className="tl-dot" /></div>
                      <div className="tl-card">
                        <div className="tl-head">
                          <div className="tl-date">
                            <time dateTime={day.dateIso}>
                              {day.d.toLocaleString("bn-BD")} {MB[day.m]} {day.y.toLocaleString("bn-BD", { useGrouping: false })}
                            </time>
                            <span className="tl-wd">{DF[day.w]}</span>
                            {rel && <span className={"tl-badge" + (isToday ? " pri" : "")}>{rel}</span>}
                          </div>
                          <div className="tl-actions">
                            <span className="cnt">{day.doneDay.toLocaleString("bn-BD")}/{day.totalDay.toLocaleString("bn-BD")}</span>
                            <button
                              type="button"
                              className="ib sm"
                              title="দৈনিক চেকে খুলুন"
                              onClick={() => { ui.setDailyStart(day.dateIso); ui.setPg("d"); }}
                            >
                              <span>দৈনিক</span><Icon name="arrow-right" />
                            </button>
                            <button
                              type="button"
                              className="ib sm"
                              title="ক্যালেন্ডারে দেখুন"
                              aria-label="ক্যালেন্ডারে দেখুন"
                              onClick={() => { ui.setY(day.y); ui.setM(day.m); ui.setPg("c"); }}
                            >
                              <Icon name="calendar-days" />
                            </button>
                          </div>
                        </div>
                        <div className="tl-tasks">
                          {day.tasks.map((t) => (
                            <div key={t.u} className={"dtk" + (t.d ? " on" : "")}>
                              <input
                                type="checkbox"
                                checked={t.d}
                                aria-label={t.t}
                                onChange={(e) => toggleTask(day.y, day.m, day.d, t.u, e.target.checked)}
                              />
                              <div className="dtk-body">
                                <Editable
                                  value={t.t}
                                  onChange={(v) => editTask(day.y, day.m, day.d, t.u, v)}
                                  onEmptyBlur={() => removeTask(day.y, day.m, day.d, t.u)}
                                />
                                {t.tm && <span className="tm-pill">{fmtTimeBn(t.tm)}</span>}
                              </div>
                              <input
                                type="time"
                                className="dtk-tm"
                                value={t.tm || ""}
                                aria-label="সময়"
                                title="সময় নির্ধারণ"
                                onChange={(e) => setTaskTime(day.y, day.m, day.d, t.u, e.target.value)}
                              />
                              <ConfirmBtn className="x" aria-label="মুছুন" onConfirm={() => removeTask(day.y, day.m, day.d, t.u)}>
                                <Icon name="x" />
                              </ConfirmBtn>
                            </div>
                          ))}
                        </div>
                      </div>
                    </li>
                  );
                })}
              </ol>
            </section>
          ))}
        </div>
      )}
    </div>
  );
}

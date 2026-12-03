"use client";
import { useRef, useState, type ReactNode } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { DF, MB } from "@/lib/constants";
import { clone, matchDates, sumTxt, uid } from "@/lib/utils";
import type { FormState, Habit } from "@/lib/types";
import Icon from "@/components/common/Icon";
import ConfirmBtn from "@/components/common/ConfirmBtn";

const DW_PRESETS: [string, number[]][] = [["প্রতিদিন", []], ["রবি–বৃহস্পতি", [0, 1, 2, 3, 4]], ["শুক্রবার", [5]], ["শুক্র–শনি", [5, 6]]];
const tg = <T,>(a: T[], x: T) => (a.includes(x) ? a.filter((y) => y !== x) : [...a, x]);

function Chip({ on, onClick, preset, children }: { on: boolean; onClick: () => void; preset?: boolean; children: ReactNode }) {
  return <button type="button" className={"ch " + (preset ? "p " : "") + (on ? "on" : "")} onClick={onClick}>{children}</button>;
}

export default function AddForm() {
  const P = usePlanner();
  const ui = useUi();
  const { cfg } = P;
  const { Y, M, form: F, setForm } = ui;
  const [fmsg, setFmsg] = useState("");
  const [taskTime, setTaskTime] = useState("");
  const dateRef = useRef<HTMLInputElement>(null);
  const H = F.type === "h";
  const e = F.edit;

  const patch = (p: Partial<FormState>) => setForm((f) => ({ ...f, arm: false, ...p }));
  const reset = () => setForm((f) => ({ ...f, name: "", newcat: "", mo: [], dw: [], from: "", to: "", dates: [], edit: null, arm: false }));
  const fm = (t: string) => { setFmsg(t); ui.msg(t); };
  const sch = { dw: F.dw, mo: F.mo, from: F.from, to: F.to, dates: F.dates };

  const nn = e ? 1 : F.name.split("\n").filter((x) => x.trim()).length || 1;
  const ds = matchDates(sch, Y);
  const preview = H
    ? `এই সময়সূচিতে ${Y} সালে ${ds.filter((x) => x[0] === Y).length} দিনের জন্য টিকের ঘর থাকবে।`
    : `${ds.length}টি তারিখে ${nn}টি কাজ করে মোট ${ds.length * nn}টি কাজ যোগ হবে।`;

  const mkHabit = (nm: string): Habit => {
    const h: Habit = { id: P.newId(), n: nm, dw: [...F.dw] };
    if (F.mo.length) h.mo = [...F.mo];
    if (F.from) h.from = F.from;
    if (F.to) h.to = F.to;
    if (F.dates.length) h.dates = [...F.dates];
    return h;
  };

  const submit = () => {
    const names = F.name.split("\n").map((x) => x.trim()).filter(Boolean);
    if (!names.length) { fm("আগে নাম লিখুন।"); return; }

    if (F.type === "c") {
      if (!ds.length) { fm("কোনো তারিখ মেলেনি। মাস, বার বা রেঞ্জ ঠিক করুন।"); return; }
      const tot = ds.length * names.length;
      if (tot > 120 && !F.arm) { setForm((f) => ({ ...f, arm: true })); fm("সতর্কতা: মোট " + tot + "টি কাজ যোগ হবে। নিশ্চিত হলে আবার “যোগ করুন” চাপুন।"); return; }
      const by = new Map<string, [number, number, number[]]>();
      ds.forEach(([y, m, d]) => {
        const k = y + "-" + m;
        const cur = by.get(k) || [y, m, []];
        cur[2].push(d);
        by.set(k, cur);
      });
      let n = 0;
      by.forEach(([y, m, dd]) => {
        P.updCal(y, m, (c) => {
          dd.forEach((d) => {
            const arr = c.d[d] || (c.d[d] = []);
            names.forEach((nm) => {
              if (!arr.some((x) => x.t === nm && (x.tm || "") === taskTime)) {
                arr.push(taskTime ? { u: uid(), t: nm, d: false, tm: taskTime, ntf: true } : { u: uid(), t: nm, d: false });
                n++;
              }
            });
          });
        });
      });
      patch({ name: "" });
      fm(n + "টি কাজ ক্যালেন্ডারে যোগ হয়েছে (" + ds.length + "টি তারিখে)। ক্যালেন্ডার ট্যাবে দেখুন।");
      return;
    }

    if (e) {
      const nm = names[0];
      P.updAllLists(Y, (L) => {
        L.forEach((c) => c.h.forEach((h) => {
          if (h.id !== e) return;
          h.n = nm;
          h.dw = [...F.dw];
          delete h.mo; delete h.from; delete h.to; delete h.dates;
          if (F.mo.length) h.mo = [...F.mo];
          if (F.from) h.from = F.from;
          if (F.to) h.to = F.to;
          if (F.dates.length) h.dates = [...F.dates];
        }));
      });
      reset();
      fm("সংরক্ষিত হয়েছে।");
      return;
    }

    const cn = F.cat === "new" ? F.newcat.trim() || "নতুন ক্যাটাগরি" : (cfg.cats[+F.cat] || { n: "নতুন ক্যাটাগরি" }).n;
    const exIdx = cfg.cats.findIndex((c) => c.n === cn);
    names.forEach((nm) => {
      const h = mkHabit(nm);
      P.updAllLists(Y, (L) => {
        let c = L.find((x) => x.n === cn);
        if (!c) { c = { n: cn, h: [] }; L.push(c); }
        c.h.push(clone(h));
      });
    });
    const patchNew: Partial<FormState> = { name: "" };
    if (F.cat === "new") { patchNew.cat = String(exIdx >= 0 ? exIdx : cfg.cats.length); patchNew.newcat = ""; }
    patch(patchNew);
    fm(names.length + "টি অভ্যাস যোগ হয়েছে। অভ্যাস ট্যাবে দেখুন।");
  };

  const startEdit = (id: string) => {
    let h: Habit | undefined;
    cfg.cats.forEach((c) => c.h.forEach((x) => { if (x.id === id) h = x; }));
    if (!h) return;
    setForm((f) => ({ ...f, type: "h", edit: h!.id, name: h!.n, mo: [...(h!.mo || [])], dw: [...(h!.dw || [])], from: h!.from || "", to: h!.to || "", dates: [...(h!.dates || [])], open: true, arm: false }));
    window.scrollTo(0, 0);
  };
  const del = (id: string) => {
    P.updAllLists(Y, (L) => { L.forEach((c) => { c.h = c.h.filter((x) => x.id !== id); }); });
    patch({ open: true });
    if (F.edit === id) reset();
  };

  const total = cfg.cats.reduce((a, c) => a + c.h.length, 0);

  return (
    <>
      <div className="fm">
        <h2>{e ? "অভ্যাস এডিট করুন" : "নতুন যোগ করুন"} <small style={{ fontWeight: 400, color: "var(--mute)" }}>(বছর: {Y})</small></h2>
        {!e && (
          <div className="row">
            <Chip on={H} onClick={() => patch({ type: "h" })}><Icon name="list-checks" />অভ্যাস (ট্র্যাকারে)</Chip>
            <Chip on={!H} onClick={() => patch({ type: "c" })}><Icon name="calendar-days" />ক্যালেন্ডারের কাজ</Chip>
          </div>
        )}

        <label>{H ? "অভ্যাসের নাম" : "কাজের নাম"}{e ? "" : " (প্রতি লাইনে একটি করে লিখুন)"}</label>
        <textarea
          id="fn" rows={e ? 1 : 3} value={F.name}
          placeholder={H ? "যেমন: তাহাজ্জুদ" : "যেমন: রিপোর্ট জমা দেওয়া"}
          onChange={(ev) => setForm((f) => ({ ...f, name: ev.target.value }))}
        />

        {H && !e && (
          <>
            <label>ক্যাটাগরি</label>
            <div className="row">
              <select value={F.cat} onChange={(ev) => patch({ cat: ev.target.value })}>
                {cfg.cats.map((c, i) => <option key={i} value={String(i)}>{c.n}</option>)}
                <option value="new">নতুন ক্যাটাগরি যোগ করুন…</option>
              </select>
              {F.cat === "new" && (
                <input type="text" value={F.newcat} placeholder="ক্যাটাগরির নাম" onChange={(ev) => setForm((f) => ({ ...f, newcat: ev.target.value }))} />
              )}
            </div>
          </>
        )}

        {!H && (
          <>
            <label htmlFor="ftm">সময় (ঐচ্ছিক)</label>
            <div className="row">
              <input id="ftm" type="time" value={taskTime} onChange={(ev) => setTaskTime(ev.target.value)} />
              {taskTime && (
                <button type="button" className="ch" onClick={() => setTaskTime("")}>সময় মুছুন</button>
              )}
            </div>
            <small className="n">সময় নির্ধারণ করলে অ্যান্ড্রয়েড অ্যাপে নির্ধারিত সময়ে পুশ নোটিফিকেশন পাবেন।</small>
          </>
        )}

        <label>কোন কোন মাসে (কিছু না বাছলে সব মাস)</label>
        <div className="row">
          <Chip preset on={!F.mo.length} onClick={() => patch({ mo: [] })}>সব মাস</Chip>
          <Chip preset on={F.mo.length === 1 && F.mo[0] === M} onClick={() => patch({ mo: [M] })}>শুধু এই মাস</Chip>
          {MB.map((x, i) => <Chip key={i} on={F.mo.includes(i)} onClick={() => patch({ mo: tg(F.mo, i) })}>{x}</Chip>)}
        </div>

        <label>কোন কোন বারে (কিছু না বাছলে প্রতিদিন)</label>
        <div className="row">
          {DW_PRESETS.map(([t, a], i) => (
            <Chip key={i} preset on={F.dw.length === a.length && a.every((x) => F.dw.includes(x))} onClick={() => patch({ dw: [...a] })}>{t}</Chip>
          ))}
          {DF.map((x, i) => <Chip key={i} on={F.dw.includes(i)} onClick={() => patch({ dw: tg(F.dw, i) })}>{x}</Chip>)}
        </div>

        <label>তারিখের রেঞ্জ (ঐচ্ছিক)</label>
        <div className="row">
          <input type="date" value={F.from} onChange={(ev) => patch({ from: ev.target.value })} /> থেকে{" "}
          <input type="date" value={F.to} onChange={(ev) => patch({ to: ev.target.value })} />
        </div>

        <label>নির্দিষ্ট তারিখ (দিলে মাস, বার ও রেঞ্জ ধরা হবে না)</label>
        <div className="row">
          <input type="date" id="fd" ref={dateRef} />
          <Chip on={false} onClick={() => { const t = dateRef.current?.value; if (t && !F.dates.includes(t)) patch({ dates: [...F.dates, t].sort() }); }}>
            <Icon name="plus" />তারিখ যোগ
          </Chip>
          {F.dates.map((t) => <Chip key={t} on onClick={() => patch({ dates: F.dates.filter((x) => x !== t) })}>{t}<Icon name="x" /></Chip>)}
        </div>

        <div className="prev" id="fp">{preview}</div>
        <div className="row">
          <button type="button" className="btn pri" onClick={submit}>{e ? "সংরক্ষণ করুন" : "যোগ করুন"}</button>
          <button type="button" className="btn" onClick={reset}>{e ? "বাতিল" : "ফর্ম মুছুন"}</button>
        </div>
        <div className="fmsg" id="fmsg">{fmsg}</div>
      </div>

      <div className="ml">
        <details open={F.open} onToggle={(ev) => { const o = ev.currentTarget.open; if (o !== F.open) setForm((f) => ({ ...f, open: o })); }}>
          <summary>আমার অভ্যাস ও সময়সূচি ({total}টি)</summary>
          {cfg.cats.map((c, ci) => (
            <div key={ci}>
              <div className="cat">{c.n}</div>
              {c.h.map((b) => (
                <div className="it" key={b.id}>
                  <span>{b.n}<br /><small>{sumTxt(b)}</small></span>
                  <button type="button" aria-label="এডিট" onClick={() => startEdit(b.id)}><Icon name="pencil" /></button>
                  <ConfirmBtn aria-label="মুছুন" onConfirm={() => del(b.id)}><Icon name="x" /></ConfirmBtn>
                </div>
              ))}
            </div>
          ))}
        </details>
      </div>
    </>
  );
}

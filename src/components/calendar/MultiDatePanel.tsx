"use client";
import { useState } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { useMultiDate } from "@/hooks/useMultiDate";
import { DF, MSH } from "@/lib/constants";
import Icon from "@/components/common/Icon";

export default function MultiDatePanel() {
  const { cfg } = usePlanner();
  const ui = useUi();
  const md = useMultiDate();
  const [min, setMin] = useState(false);
  const { MD, setMD, closeMd, pg } = ui;
  const on = MD.on && (pg === "c" || pg === "b");

  const cn: Record<string, [number, number, number]> = {};
  MD.sel.forEach((k) => {
    const [y, m] = k.split("-").map(Number);
    const kk = y + "-" + m;
    cn[kk] = [y, m, (cn[kk] ? cn[kk][2] : 0) + 1];
  });
  const summary = MD.sel.size
    ? Object.values(cn).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(([y, m, c]) => MSH[m - 1] + " " + y + " (" + c + ")").join(" · ")
    : MD.mo.size
    ? "এখন ক্যালেন্ডারে তারিখে ক্লিক করুন: বাছা " + MD.mo.size + "টি মাসেই একই তারিখ বসবে"
    : "মাস বাছুন, তারপর ক্যালেন্ডারে তারিখে ক্লিক করুন, বা বার চিপ চাপুন";

  return (
    <>
      <div className={"mdp" + (on ? " on" : "") + (min ? " min" : "")} id="mdp" role="dialog" aria-label="একাধিক তারিখে কাজ যোগ">
        <div className="mr1">
          <input
            type="text" id="mdt" placeholder="কাজের নাম লিখুন" aria-label="কাজের নাম" value={MD.text}
            onChange={(e) => setMD((s) => ({ ...s, text: e.target.value }))}
            onKeyDown={(e) => { if (e.key === "Enter") { e.preventDefault(); md.add(); } }}
          />
          <button className="ib pri" id="mda" type="button" onClick={md.add}>যোগ<b>{MD.sel.size}</b></button>
          <button className="ib" id="mdmin" type="button" aria-label="ছোট বা বড় করুন" onClick={() => setMin((v) => !v)}><Icon name="chevron-down" /></button>
          <button className="ib" id="mdx" type="button" aria-label="বাতিল" onClick={closeMd}><Icon name="x" /></button>
        </div>
        <div className="mdb">
          <div className="cr" id="mdm" aria-label="মাস">
            <button className={"mc " + (MD.mo.size === 12 ? "on" : "")} type="button" onClick={() => md.toggleMonth("all")}>সব মাস</button>
            {MSH.map((n, i) => (
              <button key={i} className={"mc " + (MD.mo.has(i) ? "on" : "")} type="button" onClick={() => md.toggleMonth(i)}>{n}</button>
            ))}
          </div>
          <div className="cr">
            <span id="mdw">
              {[0, 1, 2, 3, 4, 5, 6].map((k) => (cfg.ws + k) % 7).map((w) => (
                <button key={w} className="mc" type="button" onClick={() => md.toggleWeekday(w)}>{DF[w]}</button>
              ))}
            </span>
            <button className="mc" id="mdall" type="button" onClick={md.toggleAllDays}>সব দিন</button>
            <button className="mc" id="mdclr" type="button" onClick={md.clearSel}>মুছুন</button>
          </div>
          <div className="mds" id="mds">{summary}</div>
        </div>
      </div>
      <button className="mdfab" id="mdfab" type="button" onClick={md.open}>
        <Icon name="calendar-plus" /><span>বহু তারিখে কাজ</span>
      </button>
    </>
  );
}

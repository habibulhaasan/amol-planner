"use client";
import { useEffect, useRef, type CSSProperties } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import HabitSheet from "@/components/habit/HabitSheet";
import CalendarSheet from "@/components/calendar/CalendarSheet";
import DailyView from "@/components/daily/DailyView";
import AddForm from "@/components/form/AddForm";

export default function PageArea() {
  const { cfg } = usePlanner();
  const { pg, view, M, Y, pdfJob } = useUi();
  const first = useRef(true);

  const yg = cfg.yg || "3";
  const grid = !pdfJob && view === "y" && (pg === "h" || pg === "c" || pg === "b") && yg !== "l";
  const rows = yg === "4" ? 4 : 3;
  const cols = Math.ceil(12 / rows);

  // In the long-list year mode, scroll to the selected month's sheet.
  useEffect(() => {
    if (first.current) { first.current = false; return; }
    if (view === "y" && yg === "l" && (pg === "h" || pg === "c" || pg === "b")) {
      document.querySelector(`.sheet[data-m="${M}"]`)?.scrollIntoView({ block: "start" });
    }
  }, [M, view, pg, yg]);

  let body;
  if (pdfJob) {
    body = pdfJob.p === "c" ? <CalendarSheet key={"c" + pdfJob.m} y={Y} m={pdfJob.m} /> : <HabitSheet key={"h" + pdfJob.m} y={Y} m={pdfJob.m} />;
  } else if (pg === "d") body = <DailyView />;
  else if (pg === "i") body = <AddForm />;
  else body = <Sheets grid={grid} cols={cols} />;

  return (
    <div
      id="pages"
      className={!pdfJob && pg === "b" && !grid ? "both" : ""}
      data-cols={grid ? cols : undefined}
      data-rows={grid ? rows : undefined}
      data-yz={grid ? cfg.yz || "w" : undefined}
    >
      {body}
    </div>
  );
}

function Sheets({ grid, cols }: { grid: boolean; cols: number }) {
  const { pg, view, M, Y, MD, setM, setView } = useUi();
  const months = view === "y" ? [...Array(12).keys()] : [M];

  if (!grid) {
    return (
      <>
        {months.flatMap((m) =>
          pg === "b"
            ? [<HabitSheet key={"h" + m} y={Y} m={m} />, <CalendarSheet key={"c" + m} y={Y} m={m} />]
            : pg === "c"
            ? [<CalendarSheet key={"c" + m} y={Y} m={m} />]
            : [<HabitSheet key={"h" + m} y={Y} m={m} />]
        )}
      </>
    );
  }

  // Whole year at a glance: 12 months in a 3- or 4-row grid. Double-click a month's empty area to open it alone.
  return (
    <div
      className="ygrid"
      style={{ "--cols": cols } as CSSProperties}
      title="কোনো মাসে ডাবল-ক্লিক করলে শুধু সেই মাস খুলবে"
      onDoubleClick={(e) => {
        const t = e.target as HTMLElement;
        if (MD.on || t.closest("input,button,select,textarea,[contenteditable]")) return;
        const s = t.closest<HTMLElement>(".sheet");
        if (!s) return;
        setM(+(s.dataset.m || 0));
        setView("m");
      }}
    >
      {months.map((m) =>
        pg === "b" ? (
          <div className="ypair" key={m}>
            <HabitSheet y={Y} m={m} />
            <CalendarSheet y={Y} m={m} />
          </div>
        ) : pg === "c" ? (
          <CalendarSheet key={"c" + m} y={Y} m={m} />
        ) : (
          <HabitSheet key={"h" + m} y={Y} m={m} />
        )
      )}
    </div>
  );
}

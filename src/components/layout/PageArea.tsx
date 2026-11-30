"use client";
import { useEffect, useRef } from "react";
import { useUi } from "@/context/UiContext";
import HabitSheet from "@/components/habit/HabitSheet";
import CalendarSheet from "@/components/calendar/CalendarSheet";
import DailyView from "@/components/daily/DailyView";
import AddForm from "@/components/form/AddForm";

export default function PageArea() {
  const { pg, view, M, Y, pdfJob } = useUi();
  const first = useRef(true);

  // In "whole year" mode, scroll to the selected month's sheet.
  useEffect(() => {
    if (first.current) { first.current = false; return; }
    if (view === "y" && (pg === "h" || pg === "c" || pg === "b")) {
      document.querySelector(`.sheet[data-m="${M}"]`)?.scrollIntoView({ block: "start" });
    }
  }, [M, view, pg]);

  let body;
  if (pdfJob) {
    body = pdfJob.p === "c" ? <CalendarSheet key={"c" + pdfJob.m} y={Y} m={pdfJob.m} /> : <HabitSheet key={"h" + pdfJob.m} y={Y} m={pdfJob.m} />;
  } else if (pg === "d") body = <DailyView />;
  else if (pg === "i") body = <AddForm />;
  else body = <Sheets />;

  return <div id="pages" className={!pdfJob && pg === "b" ? "both" : ""}>{body}</div>;
}

function Sheets() {
  const { pg, view, M, Y } = useUi();
  const months = view === "y" ? [...Array(12).keys()] : [M];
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

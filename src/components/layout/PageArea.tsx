"use client";
import { useCallback, useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type RefObject } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import Icon from "@/components/common/Icon";
import HabitSheet from "@/components/habit/HabitSheet";
import CalendarSheet from "@/components/calendar/CalendarSheet";
import DailyView from "@/components/daily/DailyView";
import AddForm from "@/components/form/AddForm";
import HistoryView from "@/components/history/HistoryView";
import SettingsView from "@/components/settings/SettingsView";

interface HScrollMetrics {
  left: number;
  max: number;
  client: number;
  total: number;
}

const ZERO_SCROLL: HScrollMetrics = { left: 0, max: 0, client: 0, total: 0 };

function HScrollBar({ scrollerRef, metrics }: { scrollerRef: RefObject<HTMLDivElement | null>; metrics: HScrollMetrics }) {
  const trackRef = useRef<HTMLDivElement>(null);
  const [trackW, setTrackW] = useState(0);
  const drag = useRef<{ startX: number; startScroll: number; availTrack: number; max: number } | null>(null);

  useLayoutEffect(() => {
    const t = trackRef.current;
    if (!t) return;
    const upd = () => setTrackW(t.clientWidth);
    upd();
    const ro = new ResizeObserver(upd);
    ro.observe(t);
    return () => ro.disconnect();
  }, []);

  const thumbW = trackW > 0 && metrics.total > 0 ? Math.min(trackW, Math.max(44, Math.round((metrics.client / metrics.total) * trackW))) : 44;
  const availTrack = Math.max(1, trackW - thumbW);
  const thumbX = metrics.max > 0 ? Math.min(availTrack, Math.max(0, (metrics.left / metrics.max) * availTrack)) : 0;

  const nudge = (dir: -1 | 1) => {
    const el = scrollerRef.current;
    if (!el) return;
    el.scrollBy({ left: dir * Math.max(120, Math.round(metrics.client * 0.45)), behavior: "smooth" });
  };

  const onTrackDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (e.target !== trackRef.current) return;
    const el = scrollerRef.current;
    const t = trackRef.current;
    if (!el || !t) return;
    const r = t.getBoundingClientRect();
    const ratio = Math.max(0, Math.min(1, (e.clientX - r.left - thumbW / 2) / availTrack));
    el.scrollTo({ left: ratio * metrics.max, behavior: "smooth" });
  };

  const onThumbDown = (e: React.PointerEvent<HTMLDivElement>) => {
    const el = scrollerRef.current;
    if (!el) return;
    e.preventDefault();
    e.stopPropagation();
    e.currentTarget.setPointerCapture(e.pointerId);
    drag.current = { startX: e.clientX, startScroll: el.scrollLeft, availTrack, max: metrics.max };
  };

  const onThumbMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const d = drag.current;
    const el = scrollerRef.current;
    if (!d || !el) return;
    const dx = e.clientX - d.startX;
    el.scrollLeft = d.startScroll + (dx / d.availTrack) * d.max;
  };

  const onThumbEnd = () => { drag.current = null; };

  const onKeyDown = (e: React.KeyboardEvent<HTMLDivElement>) => {
    const el = scrollerRef.current;
    if (!el) return;
    if (e.key === "ArrowLeft") { e.preventDefault(); el.scrollLeft -= 64; }
    else if (e.key === "ArrowRight") { e.preventDefault(); el.scrollLeft += 64; }
    else if (e.key === "PageUp") { e.preventDefault(); el.scrollLeft -= Math.max(120, metrics.client * 0.75); }
    else if (e.key === "PageDown") { e.preventDefault(); el.scrollLeft += Math.max(120, metrics.client * 0.75); }
    else if (e.key === "Home") { e.preventDefault(); el.scrollLeft = 0; }
    else if (e.key === "End") { e.preventDefault(); el.scrollLeft = metrics.max; }
  };

  return (
    <div className="hscroll-dock">
      <button
        type="button" className="hs-btn" aria-label="বামে স্ক্রল করুন"
        disabled={metrics.left <= 1} onClick={() => nudge(-1)}
      >
        <Icon name="chevron-left" />
      </button>
      <div
        ref={trackRef}
        className="hs-track"
        role="scrollbar"
        aria-controls="sheet-scroll"
        aria-orientation="horizontal"
        aria-valuemin={0}
        aria-valuemax={Math.round(metrics.max)}
        aria-valuenow={Math.round(metrics.left)}
        aria-label="অনুভূমিক স্ক্রলবার"
        tabIndex={0}
        onPointerDown={onTrackDown}
        onKeyDown={onKeyDown}
      >
        <div
          className="hs-thumb"
          style={{ width: thumbW, transform: `translateX(${thumbX}px)` }}
          onPointerDown={onThumbDown}
          onPointerMove={onThumbMove}
          onPointerUp={onThumbEnd}
          onPointerCancel={onThumbEnd}
        />
      </div>
      <button
        type="button" className="hs-btn" aria-label="ডানে স্ক্রল করুন"
        disabled={metrics.left >= metrics.max - 1} onClick={() => nudge(1)}
      >
        <Icon name="chevron-right" />
      </button>
    </div>
  );
}

export default function PageArea() {
  const { cfg } = usePlanner();
  const { pg, view, M, Y, pdfJob } = useUi();
  const first = useRef(true);
  const scrollRef = useRef<HTMLDivElement>(null);
  const [hs, setHs] = useState<HScrollMetrics>(ZERO_SCROLL);

  const yg = cfg.yg || "3";
  const isSheetPage = pg === "h" || pg === "c" || pg === "b";
  const grid = !pdfJob && view === "y" && isSheetPage && yg !== "l";
  const rows = yg === "6" ? 6 : yg === "4" ? 4 : 3;
  const cols = Math.ceil(12 / rows);

  const measureScroll = useCallback(() => {
    const el = scrollRef.current;
    if (!el || pdfJob || !isSheetPage) {
      setHs((p) => (p.max === 0 && p.total === 0 ? p : ZERO_SCROLL));
      return;
    }
    const client = el.clientWidth;
    const total = el.scrollWidth;
    const max = Math.max(0, total - client);
    const left = Math.min(el.scrollLeft, max);
    setHs((p) => (p.left === left && p.max === max && p.client === client && p.total === total ? p : { left, max, client, total }));
  }, [pdfJob, isSheetPage]);

  // In the long-list year mode, scroll to the selected month's sheet.
  useEffect(() => {
    if (first.current) { first.current = false; return; }
    if (view === "y" && yg === "l" && isSheetPage) {
      document.querySelector(`.sheet[data-m="${M}"]`)?.scrollIntoView({ block: "start" });
    }
  }, [M, view, isSheetPage, yg]);

  useLayoutEffect(() => {
    measureScroll();
  }, [measureScroll, pg, view, yg, cfg.yz, cfg.zoom, pdfJob, Y, M]);

  useEffect(() => {
    const el = scrollRef.current;
    if (!el || pdfJob || !isSheetPage) return;
    const onScroll = () => measureScroll();
    el.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", measureScroll);
    const ro = new ResizeObserver(measureScroll);
    ro.observe(el);
    if (el.firstElementChild) ro.observe(el.firstElementChild);
    const raf = requestAnimationFrame(measureScroll);
    return () => {
      cancelAnimationFrame(raf);
      el.removeEventListener("scroll", onScroll);
      window.removeEventListener("resize", measureScroll);
      ro.disconnect();
    };
  }, [measureScroll, pdfJob, isSheetPage, grid, yg, view, pg]);

  const showHScroll = !pdfJob && isSheetPage && hs.max > 2;
  useEffect(() => {
    document.body.classList.toggle("has-hscroll", showHScroll);
    return () => { document.body.classList.remove("has-hscroll"); };
  }, [showHScroll]);

  let body;
  if (pdfJob) {
    body = pdfJob.p === "c" ? <CalendarSheet key={"c" + pdfJob.m} y={Y} m={pdfJob.m} /> : <HabitSheet key={"h" + pdfJob.m} y={Y} m={pdfJob.m} />;
  } else if (pg === "d") body = <DailyView />;
  else if (pg === "t") body = <HistoryView />;
  else if (pg === "s") body = <SettingsView />;
  else if (pg === "i") body = <AddForm />;
  else {
    body = (
      <>
        <div
          id="sheet-scroll"
          ref={scrollRef}
          className={"sheet-scroll" + (pg === "b" && !grid ? " both" : "")}
          tabIndex={grid || hs.max > 2 ? 0 : undefined}
          role={grid || hs.max > 2 ? "region" : undefined}
          aria-label={grid ? "বছরের ক্যালেন্ডার গ্রিড" : hs.max > 2 ? "প্ল্যানার শিট" : undefined}
        >
          <Sheets grid={grid} cols={cols} />
        </div>
        {showHScroll && <HScrollBar scrollerRef={scrollRef} metrics={hs} />}
      </>
    );
  }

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

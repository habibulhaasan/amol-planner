"use client";
import { useCallback, useEffect, useLayoutEffect, useRef, type CSSProperties, type ReactNode } from "react";
import { usePlanner } from "@/context/PlannerContext";
import { useUi } from "@/context/UiContext";
import { applyZoom, fitCal, fitHabit, zoomFactor } from "@/lib/fit";
import { themeVars } from "@/lib/utils";

/** One printable A4 sheet. Re-fits to the page whenever `fitKey` (content structure) changes. */
export default function SheetFrame({ p, m, fitKey, children }: { p: "h" | "c"; m: number; fitKey: string; children: ReactNode }) {
  const { cfg } = usePlanner();
  const { pg, view } = useUi();
  const ref = useRef<HTMLDivElement>(null);
  const zf = useCallback(() => zoomFactor(ref.current, cfg.zoom, pg), [cfg.zoom, cfg.yg, cfg.yz, pg, view]);
  const fit = useCallback(() => {
    const el = ref.current;
    if (el) (p === "c" ? fitCal : fitHabit)(el, zf);
  }, [p, zf]);

  useLayoutEffect(() => { fit(); }, [fit, fitKey]);

  useEffect(() => {
    const onResize = () => { if (ref.current) applyZoom(ref.current, zf); };
    window.addEventListener("resize", onResize);
    const pagesEl = document.getElementById("pages");
    const ro = pagesEl ? new ResizeObserver(onResize) : null;
    if (pagesEl && ro) ro.observe(pagesEl);
    const rf = () => fit();
    document.fonts?.ready.then(rf);
    document.fonts?.addEventListener("loadingdone", rf);
    return () => {
      window.removeEventListener("resize", onResize);
      ro?.disconnect();
      document.fonts?.removeEventListener("loadingdone", rf);
    };
  }, [fit, zf]);

  return (
    <div ref={ref} className="sheet" data-m={m} data-p={p} style={themeVars(cfg.theme) as CSSProperties}>
      <div className="inner">{children}</div>
    </div>
  );
}

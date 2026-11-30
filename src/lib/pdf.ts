import { flushSync } from "react-dom";
import type { PageKey } from "./types";

export type PdfKind = "p1" | "p12" | "pb1" | "pb12";
export interface PdfJob {
  p: "h" | "c";
  m: number;
}
interface Ctx {
  pg: PageKey;
  M: number;
  Y: number;
  theme: string;
  render: (job: PdfJob | null) => void; // sets the job the PageArea should render
  msg: (t: string) => void;
}

const nextFrame = () => new Promise<void>((r) => requestAnimationFrame(() => requestAnimationFrame(() => r())));

async function snap(html2canvas: any, el: HTMLElement, scale: number, theme: string) {
  const z = (el.style as any).zoom;
  (el.style as any).zoom = "1";
  el.dataset.snap = "1";
  try {
    return await html2canvas(el, {
      scale,
      backgroundColor: "#fff",
      useCORS: true,
      windowWidth: 1200,
      onclone: (doc: Document) => {
        const s = doc.createElement("style");
        s.textContent = ".ed,.tm,.dp{display:none!important}.sheet{box-shadow:none!important}";
        doc.head.appendChild(s);
        doc.querySelectorAll<HTMLInputElement>("[data-snap] input").forEach((i) => {
          const cs = doc.defaultView!.getComputedStyle(i);
          const sp = doc.createElement("span");
          if (i.type === "checkbox") {
            sp.style.cssText =
              `display:block;margin:auto;width:${cs.width};height:${cs.height};border:.3mm solid #333;border-radius:.6mm;box-sizing:border-box;background:${i.checked ? theme : "#fff"};` +
              (i.checked ? "box-shadow:inset 0 0 0 .5mm #fff;" : "");
          } else {
            sp.textContent = i.value;
            sp.style.cssText =
              `flex:1;min-width:0;display:block;overflow:hidden;white-space:nowrap;font-family:${cs.fontFamily};font-size:${cs.fontSize};font-weight:${cs.fontWeight};color:${cs.color};line-height:1.35;` +
              (i.classList.contains("nt") ? "border-bottom:.2mm solid #888;min-height:4mm;" : "");
          }
          i.replaceWith(sp);
        });
      },
    });
  } finally {
    (el.style as any).zoom = z;
    delete el.dataset.snap;
  }
}

export async function exportPdf(kind: PdfKind, ctx: Ctx) {
  const [{ default: html2canvas }, { jsPDF }] = await Promise.all([import("html2canvas"), import("jspdf")]);
  const { pg, M, Y, theme } = ctx;
  const nm = pg === "c" ? "Calendar" : "Habit-Tracker";
  const mm = String(M + 1).padStart(2, "0");
  const all = [...Array(12).keys()];
  let jobs: PdfJob[];
  let name: string;
  if (kind === "p1") { jobs = [{ p: pg as "h" | "c", m: M }]; name = `${nm}-${Y}-${mm}.pdf`; }
  else if (kind === "p12") { jobs = all.map((m) => ({ p: pg as "h" | "c", m })); name = `${nm}-${Y}.pdf`; }
  else if (kind === "pb1") { jobs = [{ p: "h", m: M }, { p: "c", m: M }]; name = `Planner-${Y}-${mm}.pdf`; }
  else { jobs = all.flatMap((m) => [{ p: "h" as const, m }, { p: "c" as const, m }]); name = `Planner-${Y}.pdf`; }

  const sy = window.scrollY;
  const pdf = new jsPDF({ unit: "mm", format: "a4", orientation: jobs[0].p === "c" ? "landscape" : "portrait", compress: true });
  try {
    for (let k = 0; k < jobs.length; k++) {
      flushSync(() => ctx.render(jobs[k]));
      window.scrollTo(0, 0);
      ctx.msg(`PDF তৈরি হচ্ছে… ${k + 1}/${jobs.length}`);
      await document.fonts.ready;
      await nextFrame();
      const el = document.querySelector<HTMLElement>(".sheet");
      if (!el) throw new Error("sheet not found");
      let c;
      try { c = await snap(html2canvas, el, 3, theme); } catch { c = await snap(html2canvas, el, 2, theme); }
      const ls = jobs[k].p === "c";
      if (k) pdf.addPage("a4", ls ? "landscape" : "portrait");
      pdf.addImage(c.toDataURL("image/png"), "PNG", 0, 0, ls ? 297 : 210, ls ? 209 : 296, undefined, "FAST");
    }
  } finally {
    flushSync(() => ctx.render(null));
    window.scrollTo(0, sy);
  }
  pdf.save(name);
  ctx.msg("PDF প্রস্তুত: " + name);
}

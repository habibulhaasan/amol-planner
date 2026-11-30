// Page-fitting logic: shrinks row height / calendar font so one month always fits one A4 sheet,
// and zooms the sheet to the available screen width.
const MMPX = 3.7795;
const setZoom = (el: HTMLElement, v: number | string) => ((el.style as any).zoom = String(v));

export function zoomFactor(el: HTMLElement | null, zoom: string | undefined, pg: string): number {
  if (zoom && zoom !== "a") return +zoom;
  const pagesEl = document.getElementById("pages");
  const av = (pagesEl && pagesEl.clientWidth) || window.innerWidth;
  if (pg === "b" && av >= 1060) return Math.min(1, (av - 44) / (507 * MMPX + 18));
  const isCal = !!el && el.dataset.p === "c";
  const fz = Math.min(1, (av - 30) / ((isCal ? 297 : 210) * MMPX));
  return window.innerWidth < 900 && isCal ? Math.max(0.5, fz) : fz;
}

export function applyZoom(el: HTMLElement, zf: () => number) {
  setZoom(el, zf());
}

export function fitHabit(el: HTMLElement, zf: () => number) {
  const inn = el.querySelector<HTMLElement>(".inner");
  if (!inn) return;
  setZoom(el, 1);
  const set = (r: number) => inn.style.setProperty("--rh", r + "mm");
  const ov = () => inn.scrollHeight - inn.clientHeight;
  let rh = 8.4;
  set(rh);
  if (ov() > 1) {
    const h1 = inn.scrollHeight;
    set(4);
    const h2 = inn.scrollHeight;
    const sl = (h1 - h2) / 4.4;
    rh = sl > 0 ? Math.min(8.4, Math.max(3.2, 4 + (inn.clientHeight - h2) / sl - 0.05)) : 4;
    set(rh);
    while (ov() > 1 && rh > 3.2) {
      rh -= 0.1;
      set(rh);
    }
    while (rh < 8.3) {
      set(rh + 0.1);
      if (ov() > 1) break;
      rh += 0.1;
    }
    set(Math.max(3.2, rh - 0.15));
  }
  setZoom(el, zf());
}

export function fitCal(el: HTMLElement, zf: () => number) {
  const cal = el.querySelector<HTMLElement>(".cal");
  if (!cal) return;
  setZoom(el, 1);
  document.body.classList.add("m1");
  let f = 8;
  const set = () => cal.style.setProperty("--cf", f + "pt");
  set();
  const over = () => Array.from(cal.querySelectorAll<HTMLElement>(".cd")).some((c) => c.scrollHeight > c.clientHeight + 1);
  while (over() && f > 4.4) {
    f -= 0.3;
    set();
  }
  document.body.classList.remove("m1");
  setZoom(el, zf());
}

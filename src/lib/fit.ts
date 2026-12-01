// Page-fitting logic: shrinks row height / calendar font so one month always fits one A4 sheet,
// and zooms the sheet to the available screen width.
const MMPX = 3.7795;
const setZoom = (el: HTMLElement, v: number | string) => ((el.style as any).zoom = String(v));

export const GRID_ZOOM_STEPS = [0.06, 0.08, 0.1, 0.15, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6, 0.75, 1, 1.25, 1.5] as const;

export function stepGridZoom(dir: 1 | -1, pg: string): string {
  const cur = zoomFactor(null, undefined, pg);
  if (dir > 0) {
    const next = GRID_ZOOM_STEPS.find((z) => z > cur + 0.015);
    return String(next ?? GRID_ZOOM_STEPS[GRID_ZOOM_STEPS.length - 1]);
  }
  for (let i = GRID_ZOOM_STEPS.length - 1; i >= 0; i--) {
    if (GRID_ZOOM_STEPS[i] < cur - 0.015) return String(GRID_ZOOM_STEPS[i]);
  }
  return String(GRID_ZOOM_STEPS[0]);
}

export function zoomFactor(el: HTMLElement | null, zoom: string | undefined, pg: string): number {
  const pagesEl = document.getElementById("pages");
  // Whole-year grid (3 or 4 rows): scale each month so the full year fits the screen at a glance.
  const cols = +(pagesEl?.dataset.cols || 0), rows = +(pagesEl?.dataset.rows || 0);
  if (pagesEl && cols && rows) {
    const cs = getComputedStyle(pagesEl);
    const padX = parseFloat(cs.paddingLeft) + parseFloat(cs.paddingRight);
    const gap = 10;
    const bn = document.querySelector<HTMLElement>(".bnav");
    const bottom = bn && getComputedStyle(bn).display !== "none" && !document.body.classList.contains("bnav-col") ? bn.offsetHeight : 0;
    const top = pagesEl.getBoundingClientRect().top + window.scrollY;
    const availW = pagesEl.clientWidth - padX - gap * (cols - 1);
    const availH = window.innerHeight - top - bottom - 24 - gap * (rows - 1);
    const isCal = pg === "c";
    const cw = pg === "b" ? 507 * MMPX + 6 : (isCal ? 297 : 210) * MMPX;
    const ch = (isCal ? 209 : 296) * MMPX;
    const yz = pagesEl.dataset.yz || "w";
    const wFit = availW / (cols * cw);
    if (yz === "s") return Math.max(0.06, Math.min(1, wFit, availH / (rows * ch))); // whole year on one screen
    if (yz === "w") return Math.max(0.06, Math.min(1, wFit)); // fit width, scroll down a little
    return Math.max(0.06, +yz || wFit); // fixed zoom
  }
  if (zoom && zoom !== "a") return +zoom;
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

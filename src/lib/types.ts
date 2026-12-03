export type PageKey = "d" | "h" | "c" | "b" | "t" | "i" | "s";
export type ViewMode = "m" | "y";

/** Schedule fields shared by habits and the "add new" form. */
export interface Sched {
  dw?: number[];
  mo?: number[];
  from?: string;
  to?: string;
  dates?: string[];
}

export interface Habit extends Sched {
  id: string;
  n: string;
  dw: number[];
}

export interface Category {
  n: string;
  h: Habit[];
}

/** users/{uid}/meta/config */
export interface Config {
  id: number; // habit id counter
  ver: number;
  ui3: number;
  title: string;
  ctitle: string;
  theme: string;
  view: ViewMode;
  pg: PageKey;
  startPg?: PageKey | "last"; // initial page after login (web & android)
  ntf?: boolean; // push notification enabled for timed calendar tasks
  dn: number; // daily view: number of days
  ws: number; // week start (0=Sun … 6=Sat)
  zoom?: string;
  yz?: string; // grid zoom: "w" fit width, "s" fit screen, or a number like "0.4"
  yg?: "l" | "3" | "4" | "6"; // whole-year layout: l=long list, 3/4/6 = number of rows in the grid
  cats: Category[]; // shared category/habit list
}

export interface TaskLine {
  t: string;
  d: boolean;
}

/** users/{uid}/habits/{YYYY-M} */
export interface MonthState {
  c: Record<string, number[]>; // habitId -> checked days
  t: TaskLine[]; // task list under the tracker
  nt: string; // monthly intention
  nl?: number; // extra task lines
  cats?: Category[]; // month-specific list (optional)
}

export interface CalTask {
  u: string;
  t: string;
  d: boolean;
  tm?: string; // optional "HH:mm" (24h) for time & Android push notifications
  ntf?: boolean; // notification toggle (defaults to true when tm is set)
}

/** users/{uid}/calendar/{YYYY-M} */
export interface CalState {
  d: Record<string, CalTask[]>; // day -> tasks
  nt: string;
}

export interface FormState {
  type: "h" | "c";
  name: string;
  cat: string;
  newcat: string;
  mo: number[];
  dw: number[];
  from: string;
  to: string;
  dates: string[];
  edit: string | null;
  arm: boolean;
  open: boolean;
}

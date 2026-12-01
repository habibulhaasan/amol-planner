import {
  ArrowDown, ArrowUp, CalendarCheck, CalendarCog, CalendarDays, CalendarPlus, CalendarRange, CheckCheck, ChevronDown,
  ChevronLeft, ChevronRight, ChevronsLeft, ChevronsRight, CirclePlus, Columns2, Contrast, CopyPlus, Download, File,
  ListChecks, ListPlus, LogOut, Minus, MoonStar, Palette, Pencil, Plus, Printer, RotateCcw, SlidersHorizontal, X,
  type LucideIcon,
} from "lucide-react";

const MAP: Record<string, LucideIcon> = {
  "arrow-down": ArrowDown, "arrow-up": ArrowUp, "calendar-check": CalendarCheck, "calendar-cog": CalendarCog,
  "calendar-days": CalendarDays, "calendar-plus": CalendarPlus, "calendar-range": CalendarRange, "check-check": CheckCheck,
  "chevron-down": ChevronDown, "chevron-left": ChevronLeft, "chevron-right": ChevronRight, "chevrons-left": ChevronsLeft,
  "chevrons-right": ChevronsRight, "circle-plus": CirclePlus, "columns-2": Columns2, contrast: Contrast, "copy-plus": CopyPlus,
  download: Download, file: File, "list-checks": ListChecks, "list-plus": ListPlus, "log-out": LogOut, minus: Minus,
  "moon-star": MoonStar, palette: Palette, pencil: Pencil, plus: Plus, printer: Printer, "rotate-ccw": RotateCcw,
  sliders: SlidersHorizontal, x: X,
};

export default function Icon({ name }: { name: string }) {
  const C = MAP[name];
  return C ? <C className="ic" aria-hidden="true" /> : null;
}

import {
  ArrowDown, ArrowRight, ArrowUp, ArrowUpDown, Bell, CalendarCheck, CalendarCog, CalendarDays, CalendarPlus, CalendarRange,
  CheckCheck, ChevronDown, ChevronLeft, ChevronRight, ChevronUp, ChevronsLeft, ChevronsRight, CirclePlus, Clock, Columns2,
  Contrast, CopyPlus, Download, File, Globe, History, ListChecks, ListPlus, LogOut, Minus, MoonStar, Palette, PanelLeftClose,
  PanelLeftOpen, Pencil, Plus, Printer, RotateCcw, Search, Settings, SlidersHorizontal, Smartphone, X, type LucideIcon,
} from "lucide-react";

const MAP: Record<string, LucideIcon> = {
  "arrow-down": ArrowDown, "arrow-right": ArrowRight, "arrow-up": ArrowUp, "arrow-up-down": ArrowUpDown, bell: Bell,
  "calendar-check": CalendarCheck, "calendar-cog": CalendarCog, "calendar-days": CalendarDays,
  "calendar-plus": CalendarPlus, "calendar-range": CalendarRange, "check-check": CheckCheck,
  "chevron-down": ChevronDown, "chevron-left": ChevronLeft, "chevron-right": ChevronRight, "chevron-up": ChevronUp,
  "chevrons-left": ChevronsLeft, "chevrons-right": ChevronsRight, "circle-plus": CirclePlus, clock: Clock,
  "columns-2": Columns2, contrast: Contrast, "copy-plus": CopyPlus, download: Download, file: File, globe: Globe, history: History,
  "list-checks": ListChecks, "list-plus": ListPlus, "log-out": LogOut, minus: Minus, "moon-star": MoonStar,
  palette: Palette, "panel-left-close": PanelLeftClose, "panel-left-open": PanelLeftOpen, pencil: Pencil, plus: Plus,
  printer: Printer, "rotate-ccw": RotateCcw, search: Search, settings: Settings, sliders: SlidersHorizontal,
  smartphone: Smartphone, x: X,
};

export default function Icon({ name }: { name: string }) {
  const C = MAP[name];
  return C ? <C className="ic" aria-hidden="true" /> : null;
}

"use client";
import { useUi } from "@/context/UiContext";
import { TIPS } from "@/lib/constants";
import { BottomNav, Sidebar } from "./Sidebar";
import TopBar from "./TopBar";
import PageArea from "./PageArea";
import Popover from "./Popover";
import MultiDatePanel from "@/components/calendar/MultiDatePanel";

export default function AppShell() {
  const { pg, toast } = useUi();
  return (
    <>
      <div className="app">
        <Sidebar />
        <div className="main">
          <TopBar />
          <div className="tip" id="tip">{TIPS[pg] || ""}</div>
          <PageArea />
        </div>
      </div>
      <BottomNav />
      <MultiDatePanel />
      <div id="toast" role="status" aria-live="polite" className={toast.on ? "on" : ""}>{toast.text}</div>
      <Popover />
    </>
  );
}

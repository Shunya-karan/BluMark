import { useState } from "react";
import Sidebar from "./Sidebar";
import Topbar from "./Topbar";
export default function AppLayout({ children }) {
  const [collapsed, setCollapsed] = useState(() => localStorage.getItem("blumark-sidebar")==="collapsed");
  const [mobile, setMobile] = useState(false);
  return (
    <div onKeyDown={(e) => { if (e.key === "Escape") setMobile(false); }}>
      <a className="sr-only focus:not-sr-only" href="#content">Skip to content</a>
      {mobile && <button aria-label="Close menu" className="fixed inset-0 z-30 bg-slate-900/50 lg:hidden" onClick={() => setMobile(false)} />}
      <Sidebar mobile={mobile} onClose={() => setMobile(false)} collapsed={!mobile && collapsed} toggle={() => {localStorage.setItem("blumark-sidebar",collapsed?"expanded":"collapsed");setCollapsed(!collapsed)}} />
      <main className={`min-h-screen transition-all ${collapsed ? "lg:ml-[76px]" : "lg:ml-64"}`}>
        <Topbar onMenu={() => setMobile(!mobile)} />
        <div id="content" className="mx-auto max-w-[1600px] p-5 sm:p-7">{children}</div>
      </main>
    </div>
  );
}

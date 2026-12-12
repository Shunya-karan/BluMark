import { Bell, Menu } from "lucide-react";
import { Link, useLocation } from "react-router-dom";
import { searchableNav } from "./Sidebar";
import { useState } from "react";
import { useAuth } from "../../hooks/useAuth";

function resolvePageTitle(pathname) {
  const exact = searchableNav.find((item) => item.to === pathname);
  if (exact) return exact.label;
  if (pathname.startsWith("/fees/structures/")) return "Fee structure details";
  if (pathname.startsWith("/fees/students/")) return "Student fee account";
  if (pathname.startsWith("/fees/accounts/")) return "Fee assignment ledger";
  if (pathname.startsWith("/fees")) return "Fees management";
  return "Account";
}

export default function Topbar({ onMenu }) {
  const { user, signOut } = useAuth();
  const { pathname } = useLocation();
  const [query, setQuery] = useState("");
  const hour = new Date().getHours();
  const matches = searchableNav.filter((n) => n.label.toLowerCase().includes(query.toLowerCase()));

  return (
    <header className="relative z-20 flex min-h-16 items-center gap-3 border-b bg-white px-4 py-2">
      <button aria-label="Open navigation" onClick={onMenu} className="lg:hidden">
        <Menu />
      </button>
      <div className="min-w-0 flex-1">
        <p className="truncate text-xs text-slate-600">
          Good {hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening"},{" "}
          {user?.fullName?.split(" ")[0]}
        </p>
        <strong>
          {user?.institution?.name || "BluMark"} / {resolvePageTitle(pathname)}
        </strong>
      </div>
      <div className="relative hidden sm:block">
        <input
          className="input"
          aria-label="Find a page"
          placeholder="Find a page…"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === "Escape") setQuery("");
          }}
        />
        {query && (
          <div className="card absolute right-0 w-56">
            {matches.map((n) => (
              <Link onClick={() => setQuery("")} className="block py-1" key={n.to} to={n.to}>
                {n.label}
              </Link>
            ))}
            {matches.length === 0 && "No matching pages"}
          </div>
        )}
      </div>
      <Link aria-label="Notifications" to="/notifications">
        <Bell size={20} />
      </Link>
      <details className="relative">
        <summary className="account-trigger" aria-label="Account menu">
          <span aria-hidden="true">&#x1F464;</span>
        </summary>
        <div className="card account-panel absolute right-0 w-48">
          {[
            ["Profile", "/profile"],
            ["Settings", "/settings"],
            ["Change password", "/change-password"],
            ["Help & support", "/help"],
          ].map(([l, to]) => (
            <Link className="block" key={to} to={to}>
              {l}
            </Link>
          ))}
          <button
            onClick={() => signOut().catch(() => window.alert("Could not sign out. Try again."))}
          >
            Sign out
          </button>
        </div>
      </details>
    </header>
  );
}

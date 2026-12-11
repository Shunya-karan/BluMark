import { useState } from "react";
import {
  BarChart3,
  Bell,
  BookOpen,
  Building2,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  ClipboardCheck,
  GraduationCap,
  LayoutDashboard,
  LogOut,
  MonitorSmartphone,
  ReceiptText,
  Settings,
  Users,
  UserRoundCog,
} from "lucide-react";
import { NavLink } from "react-router-dom";
import { usePendingDevices } from "../../hooks/usePendingDevices";
import { useAuth } from "../../hooks/useAuth";
export const nav = [
  { to: "/", icon: LayoutDashboard, label: "Overview" },
  { to: "/students", icon: GraduationCap, label: "Students" },
  { to: "/teachers", icon: Users, label: "Teachers" },

  { to: "/departments", icon: Building2, label: "Departments" },
  { to: "/courses", icon: BookOpen, label: "Teaching assignments" },
  { to: "/classes", icon: BookOpen, label: "Classes" },
  { to: "/subjects", icon: ClipboardCheck, label: "Subjects" },
  { to: "/attendance", icon: CalendarDays, label: "Attendance" },
  { to: "/timetable", icon: CalendarDays, label: "Timetable" },
  { to: "/fees", icon: ReceiptText, label: "Fees management" },
  { to: "/reports", icon: BarChart3, label: "Reports" },
  { to: "/notifications", icon: Bell, label: "Notifications" },
  { to: "/devices", icon: MonitorSmartphone, label: "Devices" },
  { to: "/settings", icon: Settings, label: "Settings" },
  { to: "/help", icon: BookOpen, label: "Help & support" },
];
export default function Sidebar({ collapsed, toggle, mobile, onClose }) {
  const { signOut } = useAuth();
  const { registrations, replacements } = usePendingDevices();
  const [signOutError, setSignOutError] = useState(false);
  return (
    <aside
      className={`${mobile ? "flex" : "hidden lg:flex"} fixed inset-y-0 left-0 z-30 flex-col workspace-sidebar transition-all ${collapsed ? "w-[76px]" : "w-64"}`}
    >
      <div className="flex h-20 items-center gap-3 px-5">
        <img src="/images/logo.png" alt="" className="h-9 w-9 rounded-lg bg-white object-contain" />
        {!collapsed && (
          <div>
            <div className="font-bold">BluMark</div>
            <div className="text-xs sidebar-caption">ADMIN PORTAL</div>
          </div>
        )}
      </div>
      <nav className="flex-1 space-y-1 overflow-y-auto px-3">
        {nav.map(({ to, icon: Icon, label }) => (
          <div key={to}>
            {!collapsed &&
              {
                "/": "Workspace",
                "/students": "People",
                "/departments": "Academics",
                "/attendance": "Attendance",
                "/notifications": "Management",
                "/settings": "Preferences",
              }[to] && (
                <p className="px-3 pt-3 text-xs font-semibold sidebar-caption">
                  {
                    {
                      "/": "Workspace",
                      "/students": "People",
                      "/departments": "Academics",
                      "/attendance": "Attendance",
                      "/notifications": "Management",
                      "/settings": "Preferences",
                    }[to]
                  }
                </p>
              )}
            <NavLink
              key={to}
              to={to}
              end={to === "/"}
              title={label}
              aria-label={label}
              onClick={onClose}
              className="flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm transition"
            >
              <span className="relative inline-flex">
                <Icon size={19} />
                {to === "/devices" && (registrations > 0 || replacements > 0) && (
                  <span className="absolute -right-1 -top-1 h-2.5 w-2.5 rounded-full bg-red-500 ring-2 ring-ink">
                    <span className="sr-only">Pending device requests</span>
                  </span>
                )}
              </span>
              {!collapsed && <span>{label}</span>}
              {to === "/devices" && !collapsed && registrations + replacements > 0 && (
                <strong>{registrations + replacements}</strong>
              )}
            </NavLink>
          </div>
        ))}
      </nav>
      <div className="border-t sidebar-divider p-3">
        <button
          aria-label="Sign out"
          onClick={() => {
            setSignOutError(false);
            signOut().catch(() => setSignOutError(true));
          }}
          className="flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm "
        >
          <LogOut size={19} />
          {!collapsed && "Sign out"}
        </button>
        {signOutError && (
          <p className="px-3 text-xs text-red-700" role="alert">
            Could not sign out. Try again.
          </p>
        )}
        <button
          aria-label={mobile ? "Close menu" : "Toggle sidebar"}
          onClick={mobile ? onClose : toggle}
          className="mt-2 flex w-full items-center justify-center rounded-xl p-2 "
        >
          {collapsed ? <ChevronRight size={18} /> : <ChevronLeft size={18} />}
        </button>
      </div>
    </aside>
  );
}

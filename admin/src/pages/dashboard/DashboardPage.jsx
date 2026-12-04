import { useEffect, useState } from "react";
import {
  ArrowUpRight,
  Activity,
  CalendarCheck,
  GraduationCap,
  UserRoundCheck,
  Users,
} from "lucide-react";
import { Link } from "react-router-dom";
import { usePendingDevices } from "../../hooks/usePendingDevices";
import PageHeader from "../../components/common/PageHeader";
import { Loading, ErrorState } from "../../components/common/DataState";
import { readable, dateTime } from "../../utils/format";
import SimpleTable from "../../components/tables/SimpleTable";
import { dashboardService } from "../../services/dashboardService";
import { errorMessage } from "../../services/api";
function Stat({ label, value, to }) {
  return (
    <Link to={to} className="overview-stat">
      <span>{label}</span>
      <strong>{value}</strong>
      <ArrowUpRight aria-hidden="true" size={16} />
    </Link>
  );
}
export default function DashboardPage() {
  const [data, setData] = useState();
  const pendingDevices = usePendingDevices();
  const [error, setError] = useState("");
  useEffect(() => {
    dashboardService
      .dashboard()
      .then((r) => setData(r.data))
      .catch((e) => setError(errorMessage(e)));
  }, []);
  if (error) return <ErrorState message={error} />;
  if (!data) return <Loading />;
  const s = data.summary;
  return (
    <>
      <div className="dashboard-heading"><PageHeader
        title="Overview"
        description={new Intl.DateTimeFormat(undefined, {
          weekday: "long",
          day: "numeric",
          month: "long",
          year: "numeric",
          timeZone: "UTC",
        }).format(new Date())}
      /></div>
      {(pendingDevices.registrations > 0 || pendingDevices.replacements > 0) && (
        <Link
          to="/devices"
          className="card mb-5 flex items-center gap-3 border border-amber-200 bg-amber-50 text-amber-900"
        >
          <span className="h-2.5 w-2.5 shrink-0 rounded-full bg-red-500" />
          <span className="flex-1 text-sm font-medium">
            {pendingDevices.registrations > 0 &&
              `${pendingDevices.registrations} new device registration${pendingDevices.registrations === 1 ? "" : "s"} awaiting approval`}
            {pendingDevices.registrations > 0 && pendingDevices.replacements > 0 && " · "}
            {pendingDevices.replacements > 0 &&
              `${pendingDevices.replacements} device replacement request${pendingDevices.replacements === 1 ? "" : "s"} awaiting approval`}
          </span>
          <span className="text-sm font-semibold">Review</span>
        </Link>
      )}
      {pendingDevices.error && (
        <p className="mb-4 text-sm text-amber-700" role="status">
          Could not refresh device requests.{" "}
          <button onClick={pendingDevices.refresh} className="underline">
            Retry
          </button>
        </p>
      )}
      <div className="overview-strip">
        <Stat
          to="/students"
          label="Students"
          value={s.users.students}
          icon={GraduationCap}
          tone="bg-emerald-50 text-emerald-700"
        />
        <Stat
          to="/teachers"
          label="Teachers"
          value={s.users.teachers}
          icon={Users}
          tone="bg-cyan-50 text-cyan-700"
        />
        <Stat
          to="/attendance"
          label="Active sessions"
          value={s.sessions.active}
          icon={UserRoundCheck}
          tone="bg-violet-50 text-violet-700"
        />
        <Stat
          to="/devices"
          label="Pending device requests"
          value={s.devices.pending + s.devices.pendingReplacementRequests}
          icon={CalendarCheck}
          tone="bg-amber-50 text-amber-700"
        />
      </div>
      <div className="overview-layout">
        <div className="min-w-0">
          <section className="card">
            <div className="schedule-heading">
              <h2 className="font-bold">Today’s schedule</h2>
              <Link to="/timetable">View timetable</Link>
            </div>
            <SimpleTable
              empty="No classes scheduled today."
              rows={data.todaySchedule}
              columns={[
                {
                  label: "Time",
                  render: (r) => r.startTime.slice(11, 16) + " – " + r.endTime.slice(11, 16),
                },
                {
                  label: "Class",
                  render: (r) =>
                    [r.classSubject.schoolClass.name, r.classSubject.schoolClass.division]
                      .filter(Boolean)
                      .join(" · "),
                },
                { label: "Subject", render: (r) => r.classSubject.subject.name },
                { label: "Teacher", render: (r) => r.classSubject.teacher.fullName },
              ]}
            />
          </section>
          <section className="card mt-5">
            <div className="mb-3 flex items-center gap-2">
              <Activity className="text-emerald-700" size={19} />
              <div>
                <h2 className="font-bold text-ink">Recent administrative activity</h2>
              </div>
            </div>
            <SimpleTable
              rows={data.recentActivity}
              columns={[
                { label: "Action", render: (r) => readable(r.action) },
                { label: "Entity", render: (r) => readable(r.entityType) },
                { label: "Performed by", render: (r) => r.actor?.fullName || "System" },
                { label: "When", render: (r) => dateTime(r.createdAt) },
              ]}
            />
          </section>
        </div>{" "}
        <div className="overview-rail">
          <section className="card">
            <h2 className="font-bold">Quick actions</h2>
            <div className="operation-links">
              {[
                ["Add students", "students"],
                ["Add teachers", "teachers"],
                ["Create a class", "classes"],
                ["Assign a teacher", "courses"],
                ["Plan a timetable", "timetable"],
                ["Send a notification", "notifications"],
              ].map(([label, path]) => (
                <Link className="operation-link" key={path} to={`/${path}?action=create`}>
                  {label}
                  <ArrowUpRight size={14} />
                </Link>
              ))}
            </div>
            <details className="mt-4 border-t pt-3">
              <summary className="cursor-pointer text-sm font-semibold">Getting started</summary>
              <ul className="mt-2 space-y-1 text-sm">
                {[
                  ["Departments", s.academics.departments],
                  ["Classes", s.academics.classes],
                  ["Subjects", s.academics.subjects],
                  ["Teachers", s.users.teachers],
                  ["Students", s.users.students],
                  ["Approved devices", s.devices.active],
                  ["Attendance sessions", s.sessions.total],
                ].map(([label, count]) => (
                  <li key={label}>
                    {label} · {count > 0 ? "Complete" : "Awaiting setup"}
                  </li>
                ))}
              </ul>
            </details>
          </section>
          <section className="card">
            <h2 className="font-bold text-ink">Institution summary</h2>
            <div className="mt-5 space-y-4 text-sm">
              {[
                ["Active sessions", s.sessions.active],
                ["Total classes", s.academics.classes],
                ["Subjects", s.academics.subjects],
                ["Pending devices", pendingDevices.registrations ?? s.devices.pending],
                [
                  "Pending replacement requests",
                  pendingDevices.replacements ?? s.devices.pendingReplacementRequests,
                ],
              ].map(([l, v]) => (
                <div
                  key={l}
                  className="flex justify-between border-b border-slate-100 pb-3 last:border-0"
                >
                  <span className="text-slate-500">{l}</span>
                  <span className="font-bold text-ink">{v}</span>
                </div>
              ))}
            </div>
          </section>
        </div>
      </div>
    </>
  );
}

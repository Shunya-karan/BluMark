import { useEffect, useState } from "react";
import { Activity, CalendarCheck, GraduationCap, UserRoundCheck, Users } from "lucide-react";
import { Link } from "react-router-dom";
import { usePendingDevices } from "../../hooks/usePendingDevices";
import PageHeader from "../../components/common/PageHeader";
import { Loading, ErrorState } from "../../components/common/DataState";
import AttendanceChart from "../../components/charts/AttendanceChart";
import SimpleTable from "../../components/tables/SimpleTable";
import { dashboardService } from "../../services/dashboardService";
import { errorMessage } from "../../services/api";
const Stat = ({ label, value, icon: Icon, tone }) => (
  <div className="card">
    <div className="flex items-start justify-between">
      <div>
        <p className="text-sm text-slate-500">{label}</p>
        <p className="mt-2 text-3xl font-bold text-ink">{value}</p>
      </div>
      <div className={`rounded-xl p-3 ${tone}`}>
        <Icon size={21} />
      </div>
    </div>
  </div>
);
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
      <PageHeader
        title={`Good day, ${data.administrator.fullName.split(" ")[0]}`}
        description={`${data.institution.name} · live institution snapshot`}
      />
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
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Stat
          label="Total students"
          value={s.users.students}
          icon={GraduationCap}
          tone="bg-emerald-50 text-emerald-700"
        />
        <Stat
          label="Total teachers"
          value={s.users.teachers}
          icon={Users}
          tone="bg-cyan-50 text-cyan-700"
        />
        <Stat
          label="Present records"
          value={s.attendance.present}
          icon={UserRoundCheck}
          tone="bg-violet-50 text-violet-700"
        />
        <Stat
          label="Attendance rate"
          value={`${s.attendance.attendancePercentage}%`}
          icon={CalendarCheck}
          tone="bg-amber-50 text-amber-700"
        />
      </div>
      <div className="mt-5 grid gap-5 xl:grid-cols-5">
        <section className="card xl:col-span-3">
          <div>
            <h2 className="font-bold text-ink">Attendance overview</h2>
            <p className="mt-1 text-sm text-slate-500">
              Aggregate records available from the backend.
            </p>
          </div>
          <AttendanceChart attendance={s.attendance} />
        </section>
        <section className="card xl:col-span-2">
          <h2 className="font-bold text-ink">Operational summary</h2>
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
      <section className="card mt-5">
        <div className="mb-3 flex items-center gap-2">
          <Activity className="text-emerald-700" size={19} />
          <div>
            <h2 className="font-bold text-ink">Recent activity</h2>
            <p className="text-sm text-slate-500">Institution audit events</p>
          </div>
        </div>
        <SimpleTable
          rows={data.recentActivity}
          columns={[
            { label: "Action", key: "action" },
            { label: "Entity", key: "entityType" },
            { label: "Performed by", render: (r) => r.actor?.fullName || "System" },
            { label: "When", render: (r) => new Date(r.createdAt).toLocaleString() },
          ]}
        />
      </section>
    </>
  );
}

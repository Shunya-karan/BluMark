import { useEffect, useState } from "react";
import { ArrowUpRight, Bell, Search } from "lucide-react";
import { Link, useSearchParams } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
  reminderFeedback,
} from "../utils/feeFormatters";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeePagination from "../components/FeePagination";

export default function OutstandingFeesPage() {
  const [searchParams] = useSearchParams();
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({
    search: "",
    classId: "",
    academicYear: "",
    overdueOnly: searchParams.get("overdue") === "true",
    page: 1,
  });
  const [classes, setClasses] = useState([]);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [remindTarget, setRemindTarget] = useState(null);
  const [busy, setBusy] = useState(false);
  const [actionError, setActionError] = useState("");

  useEffect(() => {
    const t = setTimeout(() => {
      setFilters((f) => ({ ...f, search: searchInput.trim(), page: 1 }));
    }, 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  useEffect(() => {
    adminService.classes
      .list()
      .then((res) => setClasses(res?.data?.classes ?? res?.data ?? []))
      .catch(() => {});
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .outstanding(
        {
          search: filters.search,
          classId: filters.classId,
          academicYear: filters.academicYear,
          overdueOnly: filters.overdueOnly ? "true" : undefined,
          page: filters.page,
          limit: 20,
        },
        { signal: controller.signal }
      )
      .then((res) => setData(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters, revision]);

  async function handleSendReminder() {
    if (!remindTarget) return;
    setBusy(true);
    setActionError("");
    try {
      const res = await feeService.sendReminder(remindTarget.assignmentId);
      setFeedback(reminderFeedback(remindTarget.studentName, res));
      setRemindTarget(null);
      setRevision((v) => v + 1);
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  const summary = data?.summary;
  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Outstanding & overdue fees"
        description="Monitor unpaid student receivables, prioritize overdue installments, and send reminders."
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      {summary && (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <div className="fee-kpi-card">
            <span className="text-xs text-[var(--muted)]">Total outstanding</span>
            <strong className="mt-1.5 block text-xl tabular-nums">
              {formatInrMinor(summary.totalOutstandingMinor, summary.currency)}
            </strong>
            <p className="mt-1 text-xs text-[var(--muted)]">
              Across {summary.accountsCount} open account(s)
            </p>
          </div>
          <div className="fee-kpi-card">
            <span className="text-xs text-[var(--muted)]">Total overdue</span>
            <strong
              className={`mt-1.5 block text-xl tabular-nums ${
                summary.totalOverdueMinor > 0 ? "text-rose-600 dark:text-rose-400" : ""
              }`}
            >
              {formatInrMinor(summary.totalOverdueMinor, summary.currency)}
            </strong>
            <p className="mt-1 text-xs text-[var(--muted)]">
              {summary.overdueAccountsCount} overdue account(s)
            </p>
          </div>
          <div className="fee-kpi-card">
            <span className="text-xs text-[var(--muted)]">Overdue installments</span>
            <strong className="mt-1.5 block text-xl tabular-nums">
              {summary.overdueInstallmentCount}
            </strong>
            <p className="mt-1 text-xs text-[var(--muted)]">Past due date</p>
          </div>
          <div className="fee-kpi-card">
            <span className="text-xs text-[var(--muted)]">Reminder policy</span>
            <strong className="mt-1.5 block text-sm">24-hour cooldown</strong>
            <p className="mt-1 text-xs text-[var(--muted)]">
              Prevents duplicate reminders to the same student
            </p>
          </div>
        </div>
      )}

      <section className="card space-y-4">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <label>
            <span className="label text-xs">Search</span>
            <div className="relative">
              <Search
                size={15}
                className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[var(--muted)]"
              />
              <input
                className="input pl-9"
                placeholder="Student or fee structure…"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
              />
            </div>
          </label>
          <label>
            <span className="label text-xs">Class</span>
            <select
              className="input"
              value={filters.classId}
              onChange={(e) => setFilters((f) => ({ ...f, classId: e.target.value, page: 1 }))}
            >
              <option value="">All classes</option>
              {classes.map((c) => (
                <option key={c.id} value={c.id}>
                  {[c.name, c.division].filter(Boolean).join(" ")} · {c.academicYear}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label text-xs">Academic year</span>
            <select
              className="input"
              value={filters.academicYear}
              onChange={(e) => setFilters((f) => ({ ...f, academicYear: e.target.value, page: 1 }))}
            >
              <option value="">All years</option>
              {years.map((yr) => (
                <option key={yr} value={yr}>
                  {yr}
                </option>
              ))}
            </select>
          </label>
          <label className="flex items-center gap-2 self-end pb-2 text-sm">
            <input
              type="checkbox"
              checked={filters.overdueOnly}
              onChange={(e) =>
                setFilters((f) => ({ ...f, overdueOnly: e.target.checked, page: 1 }))
              }
            />
            <span>Overdue only</span>
          </label>
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading && !data ? (
          <Loading />
        ) : (
          <>
            <SimpleTable
              rows={data?.rows || []}
              rowKey="assignmentId"
              empty="No outstanding fee accounts match the current filter."
              columns={[
                {
                  label: "Student & structure",
                  render: (r) => (
                    <div>
                      <Link
                        to={`/fees/accounts/${r.assignmentId}`}
                        className="font-semibold text-[var(--link)] hover:underline"
                      >
                        {r.studentName}
                      </Link>
                      <div className="text-xs text-[var(--muted)]">
                        {r.className} · {r.structureName} ({r.academicYear})
                      </div>
                    </div>
                  ),
                },
                {
                  label: "Next due",
                  render: (r) => formatCalendarDate(r.nextDueOn),
                },
                {
                  label: "Outstanding",
                  render: (r) => (
                    <strong className="tabular-nums">
                      {formatInrMinor(r.outstandingMinor, r.currency)}
                    </strong>
                  ),
                },
                {
                  label: "Overdue",
                  render: (r) =>
                    r.overdueMinor > 0 ? (
                      <div>
                        <strong className="tabular-nums text-rose-600 dark:text-rose-400">
                          {formatInrMinor(r.overdueMinor, r.currency)}
                        </strong>
                        <div className="text-xs text-[var(--muted)]">
                          {r.overdueInstallmentCount} installment(s)
                        </div>
                      </div>
                    ) : (
                      <span className="text-xs text-[var(--muted)]">—</span>
                    ),
                },
                {
                  label: "Reminder status",
                  render: (r) =>
                    r.cooldownActive ? (
                      <FeeBadge status="PENDING_CLEARANCE" label="Reminded <24h" />
                    ) : (
                      <span className="text-xs text-[var(--muted)]">
                        {r.lastReminderAt
                          ? `Last: ${formatCalendarDate(r.lastReminderAt)}`
                          : "Never reminded"}
                      </span>
                    ),
                },
                {
                  label: "Actions",
                  render: (r) => (
                    <div className="flex flex-wrap gap-1.5">
                      <Link
                        to={`/fees/accounts/${r.assignmentId}`}
                        className="btn-secondary px-2.5 py-1 text-xs"
                      >
                        Account
                        <ArrowUpRight size={13} />
                      </Link>
                      <button
                        type="button"
                        className="btn-primary px-2.5 py-1 text-xs"
                        disabled={r.cooldownActive}
                        onClick={() => {
                          setActionError("");
                          setRemindTarget(r);
                        }}
                      >
                        <Bell size={13} />
                        Remind
                      </button>
                    </div>
                  ),
                },
              ]}
            />

            {data && (
              <FeePagination
                page={data.page}
                limit={data.limit}
                total={data.total}
                hasMore={data.hasMore}
                onPageChange={(page) => setFilters((f) => ({ ...f, page }))}
              />
            )}
          </>
        )}
      </section>

      {remindTarget && (
        <FeeConfirmDialog
          title="Send fee reminder"
          description={`Send an in-app and email payment reminder to ${remindTarget.studentName} for ${formatInrMinor(remindTarget.outstandingMinor, remindTarget.currency)}?`}
          notice="An in-app notification and email reminder will be sent to the student. A 24-hour cooldown applies after sending."
          confirmLabel="Send reminder"
          busy={busy}
          error={actionError}
          onConfirm={handleSendReminder}
          onClose={() => setRemindTarget(null)}
        />
      )}
    </div>
  );
}

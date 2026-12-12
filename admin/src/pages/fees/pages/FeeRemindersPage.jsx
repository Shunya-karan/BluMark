import { useEffect, useState } from "react";
import { ArrowUpRight, Bell, Search } from "lucide-react";
import { Link } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
  formatTimestamp,
  reminderFeedback,
} from "../utils/feeFormatters";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeePagination from "../components/FeePagination";

export default function FeeRemindersPage() {
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({
    search: "",
    classId: "",
    academicYear: "",
    overdueOnly: false,
    page: 1,
  });
  const [classes, setClasses] = useState([]);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [target, setTarget] = useState(null);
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
      .reminders(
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

  async function handleConfirmSend() {
    if (!target) return;
    setBusy(true);
    setActionError("");
    try {
      const res = await feeService.sendReminder(target.assignmentId);
      setFeedback(reminderFeedback(target.studentName, res));
      setTarget(null);
      setRevision((v) => v + 1);
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Fee reminders"
        description="Send manual in-app and email payment reminders to students with open balances (24-hour per-student cooldown)."
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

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
            <span>Overdue accounts only</span>
          </label>
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading && !data ? (
          <Loading />
        ) : (
          <>
            <SimpleTable
              rows={data?.eligibleAccounts || []}
              rowKey="assignmentId"
              empty="No accounts with outstanding balances match your selection."
              columns={[
                {
                  label: "Student",
                  render: (r) => (
                    <div>
                      <Link
                        to={`/fees/accounts/${r.assignmentId}`}
                        className="font-semibold text-[var(--link)] hover:underline"
                      >
                        {r.studentName}
                      </Link>
                      <div className="text-xs text-[var(--muted)]">
                        {r.className} · {r.structureName}
                      </div>
                    </div>
                  ),
                },
                {
                  label: "Outstanding",
                  render: (r) => (
                    <div>
                      <strong className="tabular-nums">
                        {formatInrMinor(r.outstandingMinor, r.currency)}
                      </strong>
                      {r.overdueMinor > 0 && (
                        <div className="text-xs text-rose-600 dark:text-rose-400">
                          Overdue {formatInrMinor(r.overdueMinor, r.currency)}
                        </div>
                      )}
                    </div>
                  ),
                },
                {
                  label: "Next due",
                  render: (r) => formatCalendarDate(r.nextDueOn),
                },
                {
                  label: "Last reminder",
                  render: (r) => (
                    <span className="text-xs text-[var(--muted)]">
                      {r.lastReminderAt ? formatTimestamp(r.lastReminderAt) : "Never sent"}
                    </span>
                  ),
                },
                {
                  label: "Cooldown",
                  render: (r) =>
                    r.cooldownActive ? (
                      <FeeBadge status="PENDING_CLEARANCE" label="24h cooldown" />
                    ) : (
                      <FeeBadge status="ACTIVE" label="Eligible" />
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
                          setTarget(r);
                        }}
                      >
                        <Bell size={13} />
                        Send reminder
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

      {target && (
        <FeeConfirmDialog
          title="Send fee reminder"
          description={`Send an in-app and email payment reminder to ${target.studentName} for ${formatInrMinor(target.outstandingMinor, target.currency)}?`}
          notice="Reminders are delivered to the student's BluMark notification inbox and registered email address."
          confirmLabel="Send reminder"
          busy={busy}
          error={actionError}
          onConfirm={handleConfirmSend}
          onClose={() => setTarget(null)}
        />
      )}
    </div>
  );
}

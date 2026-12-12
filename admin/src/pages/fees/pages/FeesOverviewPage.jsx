import { useEffect, useState } from "react";
import {
  AlertTriangle,
  ArrowUpRight,
  Banknote,
  CalendarClock,
  CheckCircle2,
  Clock,
  Download,
  FilePlus2,
  IndianRupee,
  UserPlus,
  Users,
} from "lucide-react";
import { Link, useNavigate } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  enumLabel,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
} from "../utils/feeFormatters";
import AssignFeesModal from "../components/AssignFeesModal";
import FeeBadge from "../components/FeeBadge";
import {
  ClassCollectionChart,
  MonthlyCollectionChart,
  StudentStatusDonut,
} from "../components/FeeCharts";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeeStructureWizard from "../components/FeeStructureWizard";

export default function FeesOverviewPage() {
  const navigate = useNavigate();
  const [filters, setFilters] = useState({ academicYear: "", classId: "" });
  const [dashboard, setDashboard] = useState(null);
  const [classes, setClasses] = useState([]);
  const [categories, setCategories] = useState([]);
  const [structures, setStructures] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [showCreateWizard, setShowCreateWizard] = useState(false);
  const [showAssignModal, setShowAssignModal] = useState(false);
  const [confirmClearance, setConfirmClearance] = useState(null);
  const [actionBusy, setActionBusy] = useState(false);
  const [actionError, setActionError] = useState("");

  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      adminService.classes.list(),
      feeService.categories({ signal: controller.signal }),
      feeService.structures({}, { signal: controller.signal }),
    ])
      .then(([clsRes, catRes, strRes]) => {
        setClasses(clsRes?.data?.classes ?? clsRes?.data ?? []);
        setCategories(catRes?.data ?? []);
        setStructures(strRes?.data ?? []);
      })
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      });
    return () => controller.abort();
  }, [revision]);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .dashboard(
        {
          academicYear: filters.academicYear || undefined,
          classId: filters.classId || undefined,
        },
        { signal: controller.signal }
      )
      .then((res) => {
        setDashboard(res.data);
      })
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters, revision]);

  async function handleConfirmClearance() {
    if (!confirmClearance) return;
    setActionBusy(true);
    setActionError("");
    try {
      await feeService.confirmPayment(confirmClearance.id);
      setConfirmClearance(null);
      setFeedback({
        success: `Cheque payment from ${confirmClearance.studentName} confirmed and receipt issued.`,
      });
      setRevision((v) => v + 1);
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setActionBusy(false);
    }
  }

  const assignedMinor = Number(dashboard?.assignedMinor || 0);
  const payableMinor = Number(dashboard?.payableMinor || 0);
  const paidMinor = Number(dashboard?.paidMinor || 0);
  const outstandingMinor = Number(dashboard?.outstandingMinor || 0);
  const overdueMinor = Number(dashboard?.overdueMinor || 0);
  const pendingClearanceMinor = Number(dashboard?.pendingClearanceMinor || 0);
  const pendingClearanceCount = Number(dashboard?.pendingClearanceCount || 0);

  const collectionRate =
    payableMinor > 0 ? Math.min(100, Math.round((paidMinor * 100) / payableMinor)) : 0;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Fees overview"
        description="Institution-wide fee collections, outstanding balances, and actionable follow-ups."
        action={
          <div className="flex flex-wrap gap-2">
            <button
              type="button"
              className="btn-secondary"
              onClick={() => setShowAssignModal(true)}
            >
              <UserPlus size={16} />
              Assign fees
            </button>
            <button type="button" className="btn-primary" onClick={() => setShowCreateWizard(true)}>
              <FilePlus2 size={16} />
              Create structure
            </button>
          </div>
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      <section className="card flex flex-wrap items-end justify-between gap-4">
        <div className="grid flex-1 gap-3 sm:grid-cols-2 lg:max-w-xl">
          <label>
            <span className="label text-xs">Academic year</span>
            <select
              className="input"
              value={filters.academicYear}
              onChange={(e) => setFilters((f) => ({ ...f, academicYear: e.target.value }))}
            >
              <option value="">All academic years</option>
              {(dashboard?.availableAcademicYears || []).map((yr) => (
                <option key={yr} value={yr}>
                  {yr}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label text-xs">Class</span>
            <select
              className="input"
              value={filters.classId}
              onChange={(e) => setFilters((f) => ({ ...f, classId: e.target.value }))}
            >
              <option value="">All classes</option>
              {classes.map((c) => (
                <option key={c.id} value={c.id}>
                  {[c.name, c.division].filter(Boolean).join(" ")} · {c.academicYear}
                </option>
              ))}
            </select>
          </label>
        </div>

        <div className="flex flex-wrap gap-2">
          <Link to="/fees/students" className="btn-secondary text-xs">
            <Users size={15} />
            Student accounts
          </Link>
          <Link to="/fees/reports" className="btn-secondary text-xs">
            <Download size={15} />
            Export reports
          </Link>
        </div>
      </section>

      {error ? (
        <ErrorState message={error} />
      ) : loading && !dashboard ? (
        <Loading />
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Total Assigned</span>
                <IndianRupee size={16} className="text-[var(--accent)]" />
              </div>
              <strong className="mt-2 block text-2xl font-bold tabular-nums">
                {formatInrMinor(assignedMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                Net payable after adjustments: {formatInrMinor(payableMinor)}
              </p>
            </div>

            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Total Collected</span>
                <CheckCircle2 size={16} className="text-emerald-600" />
              </div>
              <strong className="mt-2 block text-2xl font-bold tabular-nums text-emerald-600 dark:text-emerald-400">
                {formatInrMinor(paidMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                Collection rate: {collectionRate}% across {dashboard?.totalStudents ?? 0} assigned
                students
              </p>
            </div>

            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Total Outstanding</span>
                <Banknote size={16} className="text-amber-600" />
              </div>
              <strong className="mt-2 block text-2xl font-bold tabular-nums">
                {formatInrMinor(outstandingMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                <Link to="/fees/outstanding" className="text-[var(--link)] hover:underline">
                  View outstanding balances →
                </Link>
              </p>
            </div>

            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Overdue Balance</span>
                <AlertTriangle size={16} className="text-rose-600" />
              </div>
              <strong
                className={`mt-2 block text-2xl font-bold tabular-nums ${
                  overdueMinor > 0 ? "text-rose-600 dark:text-rose-400" : ""
                }`}
              >
                {formatInrMinor(overdueMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                <Link
                  to="/fees/outstanding?overdue=true"
                  className="text-[var(--link)] hover:underline"
                >
                  Review overdue accounts →
                </Link>
              </p>
            </div>

            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Pending Cheque Clearance</span>
                <Clock size={16} className="text-amber-600" />
              </div>
              <strong className="mt-2 block text-2xl font-bold tabular-nums">
                {formatInrMinor(pendingClearanceMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                {pendingClearanceCount} cheque payment(s) awaiting confirmation
              </p>
            </div>

            <div className="fee-kpi-card">
              <div className="flex items-center justify-between text-xs font-medium text-[var(--muted)]">
                <span>Student Payment Status</span>
                <Users size={16} className="text-[var(--accent)]" />
              </div>
              <div className="mt-2 grid grid-cols-3 gap-2 text-center">
                <div className="fee-subpanel px-2 py-1.5">
                  <strong className="block text-base tabular-nums text-emerald-600 dark:text-emerald-400">
                    {dashboard?.paidStudents ?? 0}
                  </strong>
                  <span className="text-[11px] text-[var(--muted)]">Paid</span>
                </div>
                <div className="fee-subpanel px-2 py-1.5">
                  <strong className="block text-base tabular-nums text-amber-600 dark:text-amber-400">
                    {dashboard?.partialStudents ?? 0}
                  </strong>
                  <span className="text-[11px] text-[var(--muted)]">Partial</span>
                </div>
                <div className="fee-subpanel px-2 py-1.5">
                  <strong className="block text-base tabular-nums text-rose-600 dark:text-rose-400">
                    {dashboard?.unpaidStudents ?? 0}
                  </strong>
                  <span className="text-[11px] text-[var(--muted)]">Unpaid</span>
                </div>
              </div>
            </div>
          </div>

          <div className="grid gap-5 lg:grid-cols-3">
            <section className="card lg:col-span-2">
              <div className="mb-3 flex items-center justify-between gap-2">
                <div>
                  <h2 className="font-bold">Class-wise collection comparison</h2>
                  <p className="text-xs text-[var(--muted)]">
                    Confirmed collections vs remaining outstanding balance by class
                  </p>
                </div>
              </div>
              <ClassCollectionChart classBreakdown={dashboard?.classBreakdown || []} />
            </section>

            <section className="card">
              <h2 className="mb-1 font-bold">Student payment breakdown</h2>
              <p className="mb-2 text-xs text-[var(--muted)]">
                Assigned students grouped by current settlement status
              </p>
              <StudentStatusDonut summary={dashboard} />
            </section>
          </div>

          <div className="grid gap-5 lg:grid-cols-3">
            <section className="card lg:col-span-2">
              <div className="mb-3 flex items-center justify-between gap-2">
                <div>
                  <h2 className="font-bold">Monthly confirmed collections</h2>
                  <p className="text-xs text-[var(--muted)]">
                    Grouped by recorded payment date across confirmed entries
                  </p>
                </div>
                <Link
                  to="/fees/payments"
                  className="text-xs font-semibold text-[var(--link)] hover:underline"
                >
                  All payments →
                </Link>
              </div>
              <MonthlyCollectionChart monthlyCollections={dashboard?.monthlyCollections || []} />
            </section>

            <section className="card">
              <h2 className="mb-3 font-bold">Quick actions</h2>
              <div className="divide-y divide-[var(--line)] text-sm">
                <button
                  type="button"
                  onClick={() => setShowCreateWizard(true)}
                  className="flex w-full items-center justify-between py-2.5 text-left hover:underline"
                >
                  <span>Create fee structure</span>
                  <ArrowUpRight size={15} />
                </button>
                <button
                  type="button"
                  onClick={() => setShowAssignModal(true)}
                  className="flex w-full items-center justify-between py-2.5 text-left hover:underline"
                >
                  <span>Assign fees to students</span>
                  <ArrowUpRight size={15} />
                </button>
                <button
                  type="button"
                  onClick={() => navigate("/fees/students")}
                  className="flex w-full items-center justify-between py-2.5 text-left hover:underline"
                >
                  <span>Record manual payment</span>
                  <ArrowUpRight size={15} />
                </button>
                <Link
                  to="/fees/reminders"
                  className="flex items-center justify-between py-2.5 hover:underline"
                >
                  <span>Send fee reminders</span>
                  <ArrowUpRight size={15} />
                </Link>
                <Link
                  to="/fees/reports"
                  className="flex items-center justify-between py-2.5 hover:underline"
                >
                  <span>Export PDF / Excel reports</span>
                  <ArrowUpRight size={15} />
                </Link>
              </div>
            </section>
          </div>

          <div className="grid gap-5 lg:grid-cols-2">
            <section className="card">
              <div className="mb-3 flex items-center justify-between">
                <h2 className="font-bold">Recent payments</h2>
                <Link
                  to="/fees/payments"
                  className="text-xs font-semibold text-[var(--link)] hover:underline"
                >
                  View all
                </Link>
              </div>
              {dashboard?.recentPayments?.length ? (
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {dashboard.recentPayments.map((p) => (
                    <li key={p.id} className="flex items-center justify-between gap-3 py-2.5">
                      <div className="min-w-0">
                        <Link
                          to={`/fees/accounts/${p.assignmentId}`}
                          className="block truncate font-semibold hover:underline"
                        >
                          {p.studentName}
                        </Link>
                        <span className="block truncate text-xs text-[var(--muted)]">
                          {p.className} · {enumLabel(p.method)} · {formatCalendarDate(p.paidOn)}
                        </span>
                      </div>
                      <div className="shrink-0 text-right">
                        <strong className="block tabular-nums">
                          {formatInrMinor(p.amountMinor, p.currency)}
                        </strong>
                        <FeeBadge status={p.status} />
                      </div>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="py-6 text-center text-sm text-[var(--muted)]">
                  No fee payments recorded yet.
                </p>
              )}
            </section>

            <section className="card">
              <div className="mb-3 flex items-center justify-between">
                <h2 className="font-bold">Overdue student accounts</h2>
                <Link
                  to="/fees/outstanding?overdue=true"
                  className="text-xs font-semibold text-[var(--link)] hover:underline"
                >
                  View all
                </Link>
              </div>
              {dashboard?.overdueStudents?.length ? (
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {dashboard.overdueStudents.map((row) => (
                    <li
                      key={row.assignmentId}
                      className="flex items-center justify-between gap-3 py-2.5"
                    >
                      <div className="min-w-0">
                        <Link
                          to={`/fees/accounts/${row.assignmentId}`}
                          className="block truncate font-semibold hover:underline"
                        >
                          {row.studentName}
                        </Link>
                        <span className="block truncate text-xs text-[var(--muted)]">
                          {row.className} · {row.structureName} · Due{" "}
                          {formatCalendarDate(row.earliestOverdueOn)}
                        </span>
                      </div>
                      <div className="shrink-0 text-right">
                        <strong className="block tabular-nums text-rose-600 dark:text-rose-400">
                          {formatInrMinor(row.overdueMinor, row.currency)}
                        </strong>
                        <span className="text-xs text-[var(--muted)]">
                          Total due {formatInrMinor(row.outstandingMinor, row.currency)}
                        </span>
                      </div>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="py-6 text-center text-sm text-[var(--muted)]">
                  No overdue student accounts right now.
                </p>
              )}
            </section>

            <section className="card">
              <div className="mb-3 flex items-center justify-between">
                <h2 className="flex items-center gap-2 font-bold">
                  <CalendarClock size={17} className="text-[var(--accent)]" />
                  Upcoming installment due dates
                </h2>
              </div>
              {dashboard?.upcomingInstallments?.length ? (
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {dashboard.upcomingInstallments.map((inst) => (
                    <li
                      key={inst.installmentId}
                      className="flex items-center justify-between gap-3 py-2.5"
                    >
                      <div className="min-w-0">
                        <Link
                          to={`/fees/accounts/${inst.assignmentId}`}
                          className="block truncate font-semibold hover:underline"
                        >
                          {inst.studentName} — {inst.label}
                        </Link>
                        <span className="block truncate text-xs text-[var(--muted)]">
                          {inst.className} · {inst.structureName} · Due{" "}
                          {formatCalendarDate(inst.dueOn)}
                        </span>
                      </div>
                      <strong className="shrink-0 tabular-nums">
                        {formatInrMinor(inst.outstandingMinor, inst.currency)}
                      </strong>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="py-6 text-center text-sm text-[var(--muted)]">
                  No upcoming unpaid installments found.
                </p>
              )}
            </section>

            <section className="card">
              <div className="mb-3 flex items-center justify-between">
                <h2 className="font-bold">Pending cheque clearances</h2>
                <Link
                  to="/fees/payments?status=PENDING_CLEARANCE"
                  className="text-xs font-semibold text-[var(--link)] hover:underline"
                >
                  View all
                </Link>
              </div>
              {dashboard?.pendingClearances?.length ? (
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {dashboard.pendingClearances.map((item) => (
                    <li
                      key={item.id}
                      className="flex flex-wrap items-center justify-between gap-3 py-2.5"
                    >
                      <div className="min-w-0">
                        <Link
                          to={`/fees/accounts/${item.assignmentId}`}
                          className="block truncate font-semibold hover:underline"
                        >
                          {item.studentName}
                        </Link>
                        <span className="block truncate text-xs text-[var(--muted)]">
                          Cheque #{item.reference || "—"} · {formatCalendarDate(item.paidOn)}
                        </span>
                      </div>
                      <div className="flex items-center gap-2">
                        <strong className="tabular-nums">
                          {formatInrMinor(item.amountMinor, item.currency)}
                        </strong>
                        <button
                          type="button"
                          className="btn-primary px-2.5 py-1 text-xs"
                          onClick={() => {
                            setActionError("");
                            setConfirmClearance(item);
                          }}
                        >
                          Confirm
                        </button>
                      </div>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="py-6 text-center text-sm text-[var(--muted)]">
                  No cheques awaiting clearance.
                </p>
              )}
            </section>
          </div>
        </>
      )}

      {showCreateWizard && (
        <FeeStructureWizard
          classes={classes}
          categories={categories}
          onClose={() => setShowCreateWizard(false)}
          onCreated={({ structure, published }) => {
            setShowCreateWizard(false);
            setFeedback({
              success: published
                ? `Fee structure "${structure?.name}" created and published.`
                : `Fee structure "${structure?.name}" saved as draft.`,
            });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {showAssignModal && (
        <AssignFeesModal
          structures={structures}
          onClose={() => setShowAssignModal(false)}
          onAssigned={(res) => {
            setFeedback({
              success: `Assigned fees to ${res.assigned} student(s) (${res.alreadyAssigned} already assigned).`,
            });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {confirmClearance && (
        <FeeConfirmDialog
          title="Confirm cheque clearance"
          description={`Confirm that cheque ${confirmClearance.reference ? `#${confirmClearance.reference} ` : ""}for ${formatInrMinor(confirmClearance.amountMinor, confirmClearance.currency)} from ${confirmClearance.studentName} has cleared?`}
          notice="Confirming updates the student's ledger balance, generates an official receipt number, and notifies the student."
          confirmLabel="Confirm clearance"
          busy={actionBusy}
          error={actionError}
          onConfirm={handleConfirmClearance}
          onClose={() => setConfirmClearance(null)}
        />
      )}
    </div>
  );
}

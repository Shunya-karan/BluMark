import { useEffect, useMemo, useState } from "react";
import {
  ArrowLeft,
  Bell,
  CheckCircle,
  Download,
  IndianRupee,
  RotateCcw,
  SlidersHorizontal,
} from "lucide-react";
import { Link, useParams } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import { feeService } from "../../../services/feeService";
import {
  downloadBlob,
  enumLabel,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
  formatTimestamp,
  reminderFeedback,
} from "../utils/feeFormatters";
import FeeAdjustmentModal from "../components/FeeAdjustmentModal";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import PaymentDetailsModal from "../components/PaymentDetailsModal";
import PaymentReversalDialog from "../components/PaymentReversalDialog";
import RecordPaymentModal from "../components/RecordPaymentModal";

const TABS = [
  { id: "overview", label: "Overview" },
  { id: "installments", label: "Installments" },
  { id: "payments", label: "Payments" },
  { id: "adjustments", label: "Adjustments" },
  { id: "receipts", label: "Receipts" },
];

export default function StudentFeeDetailsPage() {
  const { studentId, assignmentId } = useParams();
  const [account, setAccount] = useState(null);
  const [selectedAssignmentId, setSelectedAssignmentId] = useState(assignmentId || "");
  const [tab, setTab] = useState("overview");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [showPayModal, setShowPayModal] = useState(false);
  const [showAdjustModal, setShowAdjustModal] = useState(false);
  const [selectedPayment, setSelectedPayment] = useState(null);
  const [reverseTarget, setReverseTarget] = useState(null);
  const [confirmClearance, setConfirmClearance] = useState(null);
  const [confirmReminder, setConfirmReminder] = useState(false);
  const [actionBusy, setActionBusy] = useState(false);
  const [actionError, setActionError] = useState("");

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");

    async function load() {
      if (studentId) {
        const res = await feeService.student(studentId, {}, { signal: controller.signal });
        const acc = res.data;
        setAccount(acc);
        setSelectedAssignmentId((prev) =>
          acc.assignments?.some((a) => a.id === prev) ? prev : acc.assignments?.[0]?.id || ""
        );
      } else if (assignmentId) {
        const detailRes = await feeService.assignment(assignmentId, { signal: controller.signal });
        const detail = detailRes.data;
        const accRes = await feeService.student(
          detail.studentId,
          {},
          { signal: controller.signal }
        );
        setAccount(accRes.data);
        setSelectedAssignmentId(assignmentId);
      }
    }

    load()
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));

    return () => controller.abort();
  }, [studentId, assignmentId, revision]);

  const activeAssignment = useMemo(
    () =>
      account?.assignments?.find((a) => a.id === selectedAssignmentId) ||
      account?.assignments?.[0] ||
      null,
    [account, selectedAssignmentId]
  );

  const adjustments = useMemo(() => {
    if (!activeAssignment) return [];
    return (activeAssignment.installments || []).flatMap((inst) =>
      (inst.adjustments || []).map((adj) => ({
        ...adj,
        installmentLabel: inst.label,
      }))
    );
  }, [activeAssignment]);

  const receipts = useMemo(() => {
    if (!activeAssignment) return [];
    return (activeAssignment.payments || []).filter((p) => Boolean(p.receiptNumber));
  }, [activeAssignment]);

  async function handleDownloadReceipt(payment) {
    try {
      const blob = await feeService.downloadReceipt(payment.id);
      downloadBlob(blob, `${payment.receiptNumber}.pdf`);
      setFeedback({ success: `Receipt ${payment.receiptNumber}.pdf downloaded.` });
    } catch (err) {
      setFeedback({ error: feeErrorMessage(err) });
    }
  }

  async function handleConfirmClearance() {
    if (!confirmClearance) return;
    setActionBusy(true);
    setActionError("");
    try {
      await feeService.confirmPayment(confirmClearance.id);
      setConfirmClearance(null);
      setSelectedPayment(null);
      setFeedback({ success: "Cheque clearance confirmed and receipt generated." });
      setRevision((v) => v + 1);
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setActionBusy(false);
    }
  }

  async function handleSendReminder() {
    if (!activeAssignment) return;
    setActionBusy(true);
    setActionError("");
    try {
      const res = await feeService.sendReminder(activeAssignment.id);
      setConfirmReminder(false);
      setFeedback(reminderFeedback(account?.student?.fullName || "Student", res));
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setActionBusy(false);
    }
  }

  const student = account?.student;
  const summary = account?.summary;

  return (
    <div className="space-y-5">
      <div>
        <Link
          to="/fees/students"
          className="inline-flex items-center gap-1.5 text-sm font-medium text-[var(--link)] hover:underline"
        >
          <ArrowLeft size={15} />
          Back to student accounts
        </Link>
      </div>

      <PageHeader
        title={student?.fullName || "Student fee account"}
        description={
          student
            ? [
                student.studentNumber ? `#${student.studentNumber}` : null,
                student.className,
                student.academicYear,
                student.email,
              ]
                .filter(Boolean)
                .join(" · ")
            : "Detailed fee ledger, installments, payments, and receipts."
        }
        action={
          activeAssignment && (
            <div className="flex flex-wrap gap-2">
              {activeAssignment.outstandingMinor > 0 && (
                <>
                  <button
                    type="button"
                    className="btn-secondary"
                    onClick={() => {
                      setActionError("");
                      setConfirmReminder(true);
                    }}
                  >
                    <Bell size={15} />
                    Send reminder
                  </button>
                  <button
                    type="button"
                    className="btn-primary"
                    onClick={() => setShowPayModal(true)}
                  >
                    <IndianRupee size={15} />
                    Record payment
                  </button>
                </>
              )}
              <button
                type="button"
                className="btn-secondary"
                onClick={() => setShowAdjustModal(true)}
              >
                <SlidersHorizontal size={15} />
                Apply adjustment
              </button>
            </div>
          )
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      {error ? (
        <ErrorState message={error} />
      ) : loading && !account ? (
        <Loading />
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Account status</span>
              <div className="mt-2">
                <FeeBadge status={summary?.status || "UNASSIGNED"} />
              </div>
              <p className="mt-1.5 text-xs text-[var(--muted)]">
                {summary?.assignmentCount ?? 0} fee assignment(s)
              </p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Net payable</span>
              <strong className="mt-1.5 block text-xl tabular-nums">
                {formatInrMinor(summary?.payableMinor, summary?.currency)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">
                Base {formatInrMinor(summary?.originalMinor, summary?.currency)}
              </p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Total paid</span>
              <strong className="mt-1.5 block text-xl tabular-nums text-emerald-600 dark:text-emerald-400">
                {formatInrMinor(summary?.paidMinor, summary?.currency)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Confirmed receipts only</p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Outstanding</span>
              <strong className="mt-1.5 block text-xl tabular-nums">
                {formatInrMinor(summary?.outstandingMinor, summary?.currency)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Remaining balance</p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Overdue</span>
              <strong
                className={`mt-1.5 block text-xl tabular-nums ${
                  (summary?.overdueMinor || 0) > 0 ? "text-rose-600 dark:text-rose-400" : ""
                }`}
              >
                {formatInrMinor(summary?.overdueMinor, summary?.currency)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Past-due installments</p>
            </div>
          </div>

          {!activeAssignment ? (
            <section className="card py-10 text-center">
              <h2 className="text-base font-bold">No fee structure assigned yet</h2>
              <p className="mt-1 text-sm text-[var(--muted)]">
                Assign a published fee structure to {student?.fullName} from Fee Structures or
                Student Accounts to track installments and payments.
              </p>
              <Link to="/fees/structures" className="btn-primary mt-4 inline-flex">
                Go to fee structures
              </Link>
            </section>
          ) : (
            <section className="card space-y-5">
              {account.assignments.length > 1 && (
                <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[var(--line)] pb-4">
                  <label className="w-full max-w-md">
                    <span className="label text-xs">Fee assignment</span>
                    <select
                      className="input"
                      value={activeAssignment.id}
                      onChange={(e) => setSelectedAssignmentId(e.target.value)}
                    >
                      {account.assignments.map((a) => (
                        <option key={a.id} value={a.id}>
                          {a.snapshot?.name || "Fee assignment"} · {a.academicYear} (
                          {formatInrMinor(a.outstandingMinor, a.currency)} due)
                        </option>
                      ))}
                    </select>
                  </label>
                  <FeeBadge status={activeAssignment.status} />
                </div>
              )}

              <div className="fee-tabs" role="tablist" aria-label="Fee account sections">
                {TABS.map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    role="tab"
                    aria-selected={tab === item.id}
                    className="fee-tab"
                    onClick={() => setTab(item.id)}
                  >
                    {item.label}
                  </button>
                ))}
              </div>

              {tab === "overview" && (
                <div className="grid gap-5 lg:grid-cols-2">
                  <div className="fee-subpanel p-4">
                    <div className="mb-3 flex items-center justify-between">
                      <h3 className="font-bold">
                        {activeAssignment.snapshot?.name || "Assigned structure"}
                      </h3>
                      <FeeBadge status={activeAssignment.status} />
                    </div>
                    <dl className="grid grid-cols-2 gap-3 text-sm">
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Academic year</dt>
                        <dd className="font-semibold">{activeAssignment.academicYear}</dd>
                      </div>
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Assigned on</dt>
                        <dd className="font-semibold">
                          {formatCalendarDate(activeAssignment.assignedAt)}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Original total</dt>
                        <dd className="font-semibold tabular-nums">
                          {formatInrMinor(
                            activeAssignment.originalMinor,
                            activeAssignment.currency
                          )}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Concessions / Charges</dt>
                        <dd className="font-semibold tabular-nums">
                          -{formatInrMinor(activeAssignment.concessionsMinor)} / +
                          {formatInrMinor(activeAssignment.chargesMinor)}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Net payable</dt>
                        <dd className="font-semibold tabular-nums">
                          {formatInrMinor(activeAssignment.payableMinor, activeAssignment.currency)}
                        </dd>
                      </div>
                      <div>
                        <dt className="text-xs text-[var(--muted)]">Outstanding</dt>
                        <dd className="font-bold tabular-nums">
                          {formatInrMinor(
                            activeAssignment.outstandingMinor,
                            activeAssignment.currency
                          )}
                        </dd>
                      </div>
                    </dl>
                  </div>

                  <div className="fee-subpanel p-4">
                    <h3 className="mb-3 font-bold">Fee structure snapshot</h3>
                    {activeAssignment.snapshot?.items?.length ? (
                      <ul className="divide-y divide-[var(--line)] text-sm">
                        {activeAssignment.snapshot.items.map((item, idx) => (
                          <li key={idx} className="flex items-center justify-between gap-2 py-2">
                            <div>
                              <div className="font-medium">{item.label}</div>
                              <div className="text-xs text-[var(--muted)]">
                                {item.category} · {item.mandatory ? "Mandatory" : "Optional"}
                              </div>
                            </div>
                            <strong className="tabular-nums">
                              {formatInrMinor(item.amountMinor, activeAssignment.currency)}
                            </strong>
                          </li>
                        ))}
                      </ul>
                    ) : (
                      <p className="text-sm text-[var(--muted)]">
                        No component snapshot available.
                      </p>
                    )}
                  </div>
                </div>
              )}

              {tab === "installments" && (
                <div className="overflow-x-auto">
                  <table className="min-w-full text-left text-sm">
                    <thead>
                      <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                        <th className="px-3 py-2.5">Installment</th>
                        <th className="px-3 py-2.5">Due date</th>
                        <th className="px-3 py-2.5 text-right">Original</th>
                        <th className="px-3 py-2.5 text-right">Adjustments</th>
                        <th className="px-3 py-2.5 text-right">Payable</th>
                        <th className="px-3 py-2.5 text-right">Paid</th>
                        <th className="px-3 py-2.5 text-right">Outstanding</th>
                        <th className="px-3 py-2.5">Status</th>
                      </tr>
                    </thead>
                    <tbody>
                      {activeAssignment.installments.map((inst) => {
                        const netAdj = (inst.chargesMinor || 0) - (inst.concessionsMinor || 0);
                        return (
                          <tr key={inst.id} className="border-b border-[var(--line)] last:border-0">
                            <td className="px-3 py-3 font-medium">{inst.label}</td>
                            <td className="px-3 py-3 text-xs">{formatCalendarDate(inst.dueOn)}</td>
                            <td className="px-3 py-3 text-right tabular-nums">
                              {formatInrMinor(inst.originalMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3 text-right tabular-nums text-xs">
                              {netAdj === 0
                                ? "—"
                                : `${netAdj > 0 ? "+" : "-"}${formatInrMinor(Math.abs(netAdj), activeAssignment.currency)}`}
                            </td>
                            <td className="px-3 py-3 text-right tabular-nums">
                              {formatInrMinor(inst.payableMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3 text-right tabular-nums text-emerald-600 dark:text-emerald-400">
                              {formatInrMinor(inst.paidMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3 text-right font-semibold tabular-nums">
                              {formatInrMinor(inst.outstandingMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3">
                              <FeeBadge status={inst.status} />
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}

              {tab === "payments" && (
                <div className="overflow-x-auto">
                  {activeAssignment.payments?.length ? (
                    <table className="min-w-full text-left text-sm">
                      <thead>
                        <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                          <th className="px-3 py-2.5">Date</th>
                          <th className="px-3 py-2.5">Method / Ref</th>
                          <th className="px-3 py-2.5">Receipt</th>
                          <th className="px-3 py-2.5 text-right">Amount</th>
                          <th className="px-3 py-2.5">Status</th>
                          <th className="px-3 py-2.5">Actions</th>
                        </tr>
                      </thead>
                      <tbody>
                        {activeAssignment.payments.map((p) => (
                          <tr key={p.id} className="border-b border-[var(--line)] last:border-0">
                            <td className="px-3 py-3">{formatCalendarDate(p.paidOn)}</td>
                            <td className="px-3 py-3">
                              <div className="font-medium">{enumLabel(p.method)}</div>
                              {p.reference && (
                                <div className="text-xs text-[var(--muted)]">{p.reference}</div>
                              )}
                            </td>
                            <td className="px-3 py-3 text-xs font-medium">
                              {p.receiptNumber || "Pending"}
                            </td>
                            <td className="px-3 py-3 text-right font-semibold tabular-nums">
                              {formatInrMinor(p.amountMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3">
                              <FeeBadge status={p.status} />
                            </td>
                            <td className="px-3 py-3">
                              <div className="flex flex-wrap gap-1.5">
                                <button
                                  type="button"
                                  className="btn-secondary px-2 py-1 text-xs"
                                  onClick={() =>
                                    setSelectedPayment({
                                      ...p,
                                      studentName: student?.fullName,
                                      structureName: activeAssignment.snapshot?.name,
                                      currency: activeAssignment.currency,
                                    })
                                  }
                                >
                                  Details
                                </button>
                                {p.receiptNumber && (
                                  <button
                                    type="button"
                                    className="btn-secondary px-2 py-1 text-xs"
                                    onClick={() => handleDownloadReceipt(p)}
                                  >
                                    <Download size={13} />
                                    PDF
                                  </button>
                                )}
                                {p.status === "PENDING_CLEARANCE" && (
                                  <button
                                    type="button"
                                    className="btn-primary px-2 py-1 text-xs"
                                    onClick={() => {
                                      setActionError("");
                                      setConfirmClearance(p);
                                    }}
                                  >
                                    <CheckCircle size={13} />
                                    Confirm
                                  </button>
                                )}
                                {p.status !== "REVERSED" && (
                                  <button
                                    type="button"
                                    className="btn-secondary px-2 py-1 text-xs text-rose-600"
                                    onClick={() =>
                                      setReverseTarget({
                                        ...p,
                                        currency: activeAssignment.currency,
                                      })
                                    }
                                  >
                                    <RotateCcw size={13} />
                                    Reverse
                                  </button>
                                )}
                              </div>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  ) : (
                    <p className="py-6 text-center text-sm text-[var(--muted)]">
                      No payments recorded for this fee assignment yet.
                    </p>
                  )}
                </div>
              )}

              {tab === "adjustments" && (
                <div className="overflow-x-auto">
                  {adjustments.length ? (
                    <table className="min-w-full text-left text-sm">
                      <thead>
                        <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                          <th className="px-3 py-2.5">Installment</th>
                          <th className="px-3 py-2.5">Kind</th>
                          <th className="px-3 py-2.5">Reason</th>
                          <th className="px-3 py-2.5">Approved by</th>
                          <th className="px-3 py-2.5">Date</th>
                          <th className="px-3 py-2.5 text-right">Amount</th>
                        </tr>
                      </thead>
                      <tbody>
                        {adjustments.map((adj) => (
                          <tr key={adj.id} className="border-b border-[var(--line)] last:border-0">
                            <td className="px-3 py-3 font-medium">{adj.installmentLabel}</td>
                            <td className="px-3 py-3">
                              <FeeBadge
                                status={adj.kind === "CHARGE" ? "PENDING_CLEARANCE" : "PAID"}
                                label={enumLabel(adj.kind)}
                              />
                            </td>
                            <td className="px-3 py-3">{adj.reason}</td>
                            <td className="px-3 py-3 text-xs">{adj.approverName || "—"}</td>
                            <td className="px-3 py-3 text-xs">{formatTimestamp(adj.createdAt)}</td>
                            <td className="px-3 py-3 text-right font-semibold tabular-nums">
                              {adj.kind === "CHARGE" ? "+" : "-"}
                              {formatInrMinor(adj.amountMinor, activeAssignment.currency)}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  ) : (
                    <p className="py-6 text-center text-sm text-[var(--muted)]">
                      No adjustments applied to this fee assignment.
                    </p>
                  )}
                </div>
              )}

              {tab === "receipts" && (
                <div className="overflow-x-auto">
                  {receipts.length ? (
                    <table className="min-w-full text-left text-sm">
                      <thead>
                        <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                          <th className="px-3 py-2.5">Receipt #</th>
                          <th className="px-3 py-2.5">Paid on</th>
                          <th className="px-3 py-2.5">Method</th>
                          <th className="px-3 py-2.5 text-right">Amount</th>
                          <th className="px-3 py-2.5">Status</th>
                          <th className="px-3 py-2.5">Download</th>
                        </tr>
                      </thead>
                      <tbody>
                        {receipts.map((r) => (
                          <tr key={r.id} className="border-b border-[var(--line)] last:border-0">
                            <td className="px-3 py-3 font-semibold">{r.receiptNumber}</td>
                            <td className="px-3 py-3">{formatCalendarDate(r.paidOn)}</td>
                            <td className="px-3 py-3">{enumLabel(r.method)}</td>
                            <td className="px-3 py-3 text-right font-semibold tabular-nums">
                              {formatInrMinor(r.amountMinor, activeAssignment.currency)}
                            </td>
                            <td className="px-3 py-3">
                              <FeeBadge
                                status={r.status}
                                label={r.status === "REVERSED" ? "Void (Reversed)" : "Issued"}
                              />
                            </td>
                            <td className="px-3 py-3">
                              <button
                                type="button"
                                className="btn-secondary px-2.5 py-1 text-xs"
                                onClick={() => handleDownloadReceipt(r)}
                              >
                                <Download size={13} />
                                Download PDF
                              </button>
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  ) : (
                    <p className="py-6 text-center text-sm text-[var(--muted)]">
                      No receipts have been issued for this fee assignment yet.
                    </p>
                  )}
                </div>
              )}
            </section>
          )}
        </>
      )}

      {showPayModal && activeAssignment && (
        <RecordPaymentModal
          assignment={{ ...activeAssignment, studentName: student?.fullName }}
          onClose={() => setShowPayModal(false)}
          onRecorded={() => {
            setShowPayModal(false);
            setFeedback({ success: "Payment recorded successfully." });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {showAdjustModal && activeAssignment && (
        <FeeAdjustmentModal
          assignment={{ ...activeAssignment, studentName: student?.fullName }}
          onClose={() => setShowAdjustModal(false)}
          onAdjusted={() => {
            setShowAdjustModal(false);
            setFeedback({ success: "Fee adjustment applied." });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {selectedPayment && (
        <PaymentDetailsModal
          payment={selectedPayment}
          busy={actionBusy}
          onDownloadReceipt={handleDownloadReceipt}
          onConfirmClearance={(p) => {
            setActionError("");
            setConfirmClearance(p);
          }}
          onRequestReverse={(p) => {
            setSelectedPayment(null);
            setReverseTarget(p);
          }}
          onClose={() => setSelectedPayment(null)}
        />
      )}

      {reverseTarget && (
        <PaymentReversalDialog
          payment={reverseTarget}
          onClose={() => setReverseTarget(null)}
          onReversed={() => {
            setReverseTarget(null);
            setFeedback({ success: "Payment reversed and student balance updated." });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {confirmClearance && (
        <FeeConfirmDialog
          title="Confirm cheque clearance"
          description={`Confirm cheque clearance for ${formatInrMinor(confirmClearance.amountMinor, activeAssignment?.currency)}?`}
          notice="Confirming updates the student's paid balance, issues a receipt, and sends an in-app notification."
          confirmLabel="Confirm clearance"
          busy={actionBusy}
          error={actionError}
          onConfirm={handleConfirmClearance}
          onClose={() => setConfirmClearance(null)}
        />
      )}

      {confirmReminder && activeAssignment && (
        <FeeConfirmDialog
          title="Send fee reminder"
          description={`Send an in-app and email fee balance reminder to ${student?.fullName} for ${formatInrMinor(activeAssignment.outstandingMinor, activeAssignment.currency)}?`}
          notice="An in-app notification and email reminder will be sent. Reminders are rate-limited to one per student every 24 hours."
          confirmLabel="Send reminder"
          busy={actionBusy}
          error={actionError}
          onConfirm={handleSendReminder}
          onClose={() => setConfirmReminder(false)}
        />
      )}
    </div>
  );
}

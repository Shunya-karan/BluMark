import { Download, RotateCcw, CheckCircle } from "lucide-react";
import Modal from "../../../components/common/Modal";
import {
  enumLabel,
  formatCalendarDate,
  formatInrMinor,
  formatTimestamp,
} from "../utils/feeFormatters";
import FeeBadge from "./FeeBadge";

export default function PaymentDetailsModal({
  payment,
  busy = false,
  onDownloadReceipt,
  onConfirmClearance,
  onRequestReverse,
  onClose,
}) {
  if (!payment) return null;

  return (
    <Modal
      title="Payment details"
      subtitle={`${payment.studentName || "Student"} · ${payment.structureName || "Fee payment"}`}
      size="lg"
      closeDisabled={busy}
      onClose={onClose}
    >
      <div className="space-y-4">
        <div className="fee-subpanel flex flex-wrap items-center justify-between gap-3 p-4">
          <div>
            <p className="text-xs text-[var(--muted)]">Amount</p>
            <strong className="text-2xl tabular-nums text-[var(--text)]">
              {formatInrMinor(payment.amountMinor, payment.currency)}
            </strong>
          </div>
          <FeeBadge status={payment.status} />
        </div>

        <dl className="grid gap-3 text-sm sm:grid-cols-2">
          <div>
            <dt className="text-xs text-[var(--muted)]">Payment date</dt>
            <dd className="font-medium">{formatCalendarDate(payment.paidOn)}</dd>
          </div>
          <div>
            <dt className="text-xs text-[var(--muted)]">Method</dt>
            <dd className="font-medium">{enumLabel(payment.method)}</dd>
          </div>
          <div>
            <dt className="text-xs text-[var(--muted)]">Reference</dt>
            <dd className="font-medium break-all">{payment.reference || "—"}</dd>
          </div>
          <div>
            <dt className="text-xs text-[var(--muted)]">Receipt number</dt>
            <dd className="font-medium">{payment.receiptNumber || "Pending clearance"}</dd>
          </div>
          <div>
            <dt className="text-xs text-[var(--muted)]">Recorded by</dt>
            <dd className="font-medium">{payment.recorderName || "—"}</dd>
          </div>
          <div>
            <dt className="text-xs text-[var(--muted)]">Recorded at</dt>
            <dd className="font-medium">{formatTimestamp(payment.createdAt)}</dd>
          </div>
          {payment.remarks && (
            <div className="sm:col-span-2">
              <dt className="text-xs text-[var(--muted)]">Remarks</dt>
              <dd className="font-medium">{payment.remarks}</dd>
            </div>
          )}
        </dl>

        {payment.status === "REVERSED" && (
          <div className="fee-alert-danger space-y-1 rounded-xl p-3 text-sm">
            <strong className="block">Payment reversed</strong>
            <p>Reason: {payment.reversalReason || "Not recorded"}</p>
            <p className="text-xs opacity-90">
              Reversed by {payment.reversedByName || "Administrator"} on{" "}
              {formatTimestamp(payment.reversedAt)}
            </p>
          </div>
        )}

        <div>
          <h3 className="mb-2 text-sm font-semibold">Installment allocations</h3>
          <div className="overflow-x-auto rounded-xl border border-[var(--line)]">
            <table className="min-w-full text-left text-sm">
              <thead>
                <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                  <th className="px-3 py-2">Installment</th>
                  <th className="px-3 py-2 text-right">Allocated</th>
                </tr>
              </thead>
              <tbody>
                {payment.allocations?.length ? (
                  payment.allocations.map((al) => (
                    <tr
                      key={al.installmentId}
                      className="border-b border-[var(--line)] last:border-0"
                    >
                      <td className="px-3 py-2">{al.label}</td>
                      <td className="px-3 py-2 text-right font-semibold tabular-nums">
                        {formatInrMinor(al.amountMinor, payment.currency)}
                      </td>
                    </tr>
                  ))
                ) : (
                  <tr>
                    <td colSpan={2} className="px-3 py-4 text-center text-[var(--muted)]">
                      No allocation breakdown available.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[var(--line)] pt-4">
          <div className="flex flex-wrap gap-2">
            {payment.receiptNumber && onDownloadReceipt && (
              <button
                type="button"
                className="btn-secondary text-xs"
                disabled={busy}
                onClick={() => onDownloadReceipt(payment)}
              >
                <Download size={15} />
                Download receipt
              </button>
            )}
            {payment.status === "PENDING_CLEARANCE" && onConfirmClearance && (
              <button
                type="button"
                className="btn-primary text-xs"
                disabled={busy}
                onClick={() => onConfirmClearance(payment)}
              >
                <CheckCircle size={15} />
                Confirm clearance
              </button>
            )}
            {payment.status !== "REVERSED" && onRequestReverse && (
              <button
                type="button"
                className="btn bg-rose-600 text-xs text-white hover:bg-rose-700"
                disabled={busy}
                onClick={() => onRequestReverse(payment)}
              >
                <RotateCcw size={15} />
                Reverse payment
              </button>
            )}
          </div>
          <button type="button" className="btn-secondary" disabled={busy} onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </Modal>
  );
}

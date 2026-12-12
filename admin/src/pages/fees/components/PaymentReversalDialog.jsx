import { useState } from "react";
import Modal from "../../../components/common/Modal";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatCalendarDate, formatInrMinor } from "../utils/feeFormatters";

export default function PaymentReversalDialog({ payment, onReversed, onClose }) {
  const [reason, setReason] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();
    const trimmed = reason.trim();
    if (trimmed.length < 5) {
      setError("Enter a reversal reason of at least 5 characters.");
      return;
    }
    setBusy(true);
    setError("");
    try {
      const res = await feeService.reversePayment(payment.id, trimmed);
      onReversed?.(res.data);
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal
      title="Reverse payment"
      subtitle={`${formatInrMinor(payment.amountMinor, payment.currency)} · ${formatCalendarDate(payment.paidOn)}`}
      size="md"
      closeDisabled={busy}
      onClose={onClose}
    >
      <form className="space-y-4" onSubmit={handleSubmit}>
        <div className="fee-alert-warning rounded-xl p-3 text-xs leading-relaxed">
          Reversing this entry restores the student&apos;s outstanding installment balance and marks
          any issued receipt as void. BluMark does not process external refunds automatically.
        </div>

        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}

        <label>
          <span className="label">Reason for reversal (minimum 5 characters)</span>
          <textarea
            rows={3}
            minLength={5}
            maxLength={500}
            className="input"
            placeholder="e.g., Cheque bounced / Duplicate entry recorded"
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            required
          />
        </label>

        <div className="flex flex-wrap justify-end gap-2 pt-2">
          <button type="button" className="btn-secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button
            type="submit"
            disabled={busy}
            className="btn bg-rose-600 text-white hover:bg-rose-700"
          >
            {busy ? "Reversing…" : "Confirm reversal"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

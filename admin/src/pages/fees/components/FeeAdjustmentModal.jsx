import { useMemo, useState } from "react";
import Modal from "../../../components/common/Modal";
import { feeService } from "../../../services/feeService";
import {
  ADJUSTMENT_KINDS,
  feeErrorMessage,
  formatInrMinor,
  rupeesToMinor,
} from "../utils/feeFormatters";

export default function FeeAdjustmentModal({ assignment, onAdjusted, onClose }) {
  const installments = assignment?.installments || [];
  const [installmentId, setInstallmentId] = useState(
    () => installments.find((i) => i.outstandingMinor > 0)?.id || installments[0]?.id || ""
  );
  const [kind, setKind] = useState("DISCOUNT");
  const [amountInput, setAmountInput] = useState("");
  const [reason, setReason] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const selectedInstallment = installments.find((i) => i.id === installmentId);

  const preview = useMemo(() => {
    if (!selectedInstallment) return null;
    try {
      const amountMinor = rupeesToMinor(amountInput);
      const isCharge = kind === "CHARGE";
      const projectedPayable = isCharge
        ? selectedInstallment.payableMinor + amountMinor
        : selectedInstallment.payableMinor - amountMinor;
      const projectedOutstanding = isCharge
        ? selectedInstallment.outstandingMinor + amountMinor
        : selectedInstallment.outstandingMinor - amountMinor;
      return { amountMinor, projectedPayable, projectedOutstanding, valid: true };
    } catch {
      return null;
    }
  }, [selectedInstallment, amountInput, kind]);

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");
    if (!installmentId || !selectedInstallment) {
      setError("Select an installment.");
      return;
    }
    let amountMinor;
    try {
      amountMinor = rupeesToMinor(amountInput);
    } catch (err) {
      setError(err.message);
      return;
    }
    if (kind !== "CHARGE" && amountMinor > selectedInstallment.outstandingMinor) {
      setError(
        `Concession exceeds the remaining installment balance (${formatInrMinor(selectedInstallment.outstandingMinor)}).`
      );
      return;
    }
    if (reason.trim().length < 5) {
      setError("Provide a reason of at least 5 characters.");
      return;
    }

    setBusy(true);
    try {
      const res = await feeService.adjustFees({
        assignmentId: assignment.id,
        installmentId,
        kind,
        amountMinor,
        reason: reason.trim(),
      });
      onAdjusted?.(res.data);
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal
      title="Apply fee adjustment"
      subtitle={`${assignment.studentName || "Student"} · ${assignment.snapshot?.name || "Fee account"}`}
      size="md"
      closeDisabled={busy}
      onClose={onClose}
    >
      <form className="space-y-4" onSubmit={handleSubmit}>
        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}

        <label>
          <span className="label">Installment</span>
          <select
            className="input"
            value={installmentId}
            onChange={(e) => setInstallmentId(e.target.value)}
            required
          >
            {installments.map((inst) => (
              <option key={inst.id} value={inst.id}>
                {inst.label} · Outstanding {formatInrMinor(inst.outstandingMinor)}
              </option>
            ))}
          </select>
        </label>

        <div className="grid gap-3 sm:grid-cols-2">
          <label>
            <span className="label">Adjustment kind</span>
            <select className="input" value={kind} onChange={(e) => setKind(e.target.value)}>
              {ADJUSTMENT_KINDS.map((k) => (
                <option key={k.value} value={k.value}>
                  {k.label}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label">Amount (₹)</span>
            <input
              className="input tabular-nums"
              inputMode="decimal"
              placeholder="0.00"
              value={amountInput}
              onChange={(e) => setAmountInput(e.target.value)}
              required
            />
          </label>
        </div>

        <label>
          <span className="label">Reason (5–500 chars)</span>
          <textarea
            rows={3}
            minLength={5}
            maxLength={500}
            className="input"
            placeholder="Document why this concession, waiver, or charge is applied"
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            required
          />
        </label>

        {selectedInstallment && (
          <div className="fee-subpanel grid grid-cols-2 gap-3 p-3 text-xs">
            <div>
              <span className="text-[var(--muted)]">Current outstanding</span>
              <strong className="mt-0.5 block text-sm tabular-nums">
                {formatInrMinor(selectedInstallment.outstandingMinor)}
              </strong>
            </div>
            <div>
              <span className="text-[var(--muted)]">Projected outstanding</span>
              <strong
                className={`mt-0.5 block text-sm tabular-nums ${
                  preview && preview.projectedOutstanding < 0 ? "text-rose-500" : ""
                }`}
              >
                {preview ? formatInrMinor(preview.projectedOutstanding) : "—"}
              </strong>
            </div>
          </div>
        )}

        <div className="flex flex-wrap justify-end gap-2 border-t border-[var(--line)] pt-4">
          <button type="button" className="btn-secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button type="submit" className="btn-primary" disabled={busy}>
            {busy ? "Applying…" : "Apply adjustment"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

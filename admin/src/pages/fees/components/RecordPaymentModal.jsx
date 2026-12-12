import { useEffect, useMemo, useRef, useState } from "react";
import { Info } from "lucide-react";
import Modal from "../../../components/common/Modal";
import { feeService } from "../../../services/feeService";
import {
  PAYMENT_METHOD_REQUIRES_REF,
  PAYMENT_METHODS,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
  minorToRupeesInput,
  rupeesToMinor,
  todayKolkata,
} from "../utils/feeFormatters";

export default function RecordPaymentModal({ assignment, onRecorded, onClose }) {
  const unpaidInstallments = useMemo(
    () => (assignment?.installments || []).filter((inst) => inst.outstandingMinor > 0),
    [assignment]
  );

  const [allocInputs, setAllocInputs] = useState(() =>
    Object.fromEntries(unpaidInstallments.map((inst) => [inst.id, ""]))
  );
  const [method, setMethod] = useState("CASH");
  const [paidOn, setPaidOn] = useState(todayKolkata());
  const [reference, setReference] = useState("");
  const [remarks, setRemarks] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  // Preserve the exact same idempotencyKey when retrying the exact same payload after a transient failure.
  const idempotencyRef = useRef({ fingerprint: null, key: null });

  useEffect(() => {
    setAllocInputs(Object.fromEntries(unpaidInstallments.map((inst) => [inst.id, ""])));
    idempotencyRef.current = { fingerprint: null, key: null };
  }, [assignment?.id]);

  const parsedAllocations = useMemo(() => {
    const rows = [];
    let totalMinor = 0;
    let validationError = "";
    for (const inst of unpaidInstallments) {
      const raw = String(allocInputs[inst.id] ?? "").trim();
      if (!raw) continue;
      try {
        const amt = rupeesToMinor(raw, { allowZero: true });
        if (amt === 0) continue;
        if (amt > inst.outstandingMinor) {
          validationError = `${inst.label}: allocation (${formatInrMinor(amt)}) exceeds outstanding (${formatInrMinor(inst.outstandingMinor)}).`;
        }
        rows.push({ installmentId: inst.id, amountMinor: amt });
        totalMinor += amt;
      } catch (err) {
        validationError = `${inst.label}: ${err.message}`;
      }
    }
    return { rows, totalMinor, validationError };
  }, [allocInputs, unpaidInstallments]);

  function fillOldestDue() {
    if (!unpaidInstallments.length) return;
    const first = unpaidInstallments[0];
    setAllocInputs((prev) => ({
      ...Object.fromEntries(Object.keys(prev).map((k) => [k, ""])),
      [first.id]: minorToRupeesInput(first.outstandingMinor),
    }));
  }

  function fillAllOutstanding() {
    setAllocInputs(
      Object.fromEntries(
        unpaidInstallments.map((inst) => [inst.id, minorToRupeesInput(inst.outstandingMinor)])
      )
    );
  }

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");
    if (parsedAllocations.validationError) {
      setError(parsedAllocations.validationError);
      return;
    }
    if (parsedAllocations.rows.length === 0 || parsedAllocations.totalMinor <= 0) {
      setError("Allocate an amount to at least one installment.");
      return;
    }
    if (!paidOn || paidOn > todayKolkata()) {
      setError("Payment date must be today or in the past.");
      return;
    }
    const trimmedRef = reference.trim();
    if (PAYMENT_METHOD_REQUIRES_REF.has(method) && !trimmedRef) {
      setError("A transaction/cheque reference is required for this payment method.");
      return;
    }

    const basePayload = {
      assignmentId: assignment.id,
      amountMinor: parsedAllocations.totalMinor,
      paidOn,
      method,
      ...(trimmedRef ? { reference: trimmedRef } : {}),
      ...(remarks.trim() ? { remarks: remarks.trim() } : {}),
      allocations: parsedAllocations.rows,
    };

    const fingerprint = JSON.stringify(basePayload);
    if (idempotencyRef.current.fingerprint !== fingerprint || !idempotencyRef.current.key) {
      idempotencyRef.current = { fingerprint, key: crypto.randomUUID() };
    }

    setBusy(true);
    try {
      const res = await feeService.recordPayment({
        ...basePayload,
        idempotencyKey: idempotencyRef.current.key,
      });
      idempotencyRef.current = { fingerprint: null, key: null };
      onRecorded?.(res.data);
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  const requiresRef = PAYMENT_METHOD_REQUIRES_REF.has(method);

  return (
    <Modal
      title="Record manual payment"
      subtitle={`${assignment.studentName || "Student"} · ${assignment.snapshot?.name || "Fee account"}`}
      size="lg"
      closeDisabled={busy}
      onClose={onClose}
    >
      <form className="space-y-4" onSubmit={handleSubmit}>
        <div className="fee-alert-info flex items-start gap-2.5 rounded-xl p-3 text-xs leading-relaxed">
          <Info size={16} className="mt-0.5 shrink-0" />
          <span>
            Record a payment received outside BluMark. Student balances and receipts update upon
            confirmation.
          </span>
        </div>

        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}

        <div className="space-y-2">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h3 className="text-sm font-semibold">Installment allocations</h3>
            <div className="flex gap-2">
              <button
                type="button"
                className="btn-secondary px-2.5 py-1 text-xs"
                onClick={fillOldestDue}
                disabled={unpaidInstallments.length === 0}
              >
                Fill oldest due
              </button>
              <button
                type="button"
                className="btn-secondary px-2.5 py-1 text-xs"
                onClick={fillAllOutstanding}
                disabled={unpaidInstallments.length === 0}
              >
                Pay full ({formatInrMinor(assignment.outstandingMinor)})
              </button>
            </div>
          </div>

          {unpaidInstallments.length === 0 ? (
            <p className="text-sm text-[var(--muted)]">
              All installments on this assignment are already fully settled.
            </p>
          ) : (
            <div className="overflow-x-auto rounded-xl border border-[var(--line)]">
              <table className="min-w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                    <th className="px-3 py-2">Installment</th>
                    <th className="px-3 py-2">Due date</th>
                    <th className="px-3 py-2 text-right">Outstanding</th>
                    <th className="w-44 px-3 py-2">Allocate (₹)</th>
                  </tr>
                </thead>
                <tbody>
                  {unpaidInstallments.map((inst) => (
                    <tr key={inst.id} className="border-b border-[var(--line)] last:border-0">
                      <td className="px-3 py-2 font-medium">{inst.label}</td>
                      <td className="px-3 py-2 text-xs text-[var(--muted)]">
                        {formatCalendarDate(inst.dueOn)}
                      </td>
                      <td className="px-3 py-2 text-right tabular-nums">
                        {formatInrMinor(inst.outstandingMinor)}
                      </td>
                      <td className="px-3 py-2">
                        <div className="flex items-center gap-1.5">
                          <input
                            className="input py-1.5 text-right tabular-nums"
                            inputMode="decimal"
                            placeholder="0.00"
                            aria-label={`Allocate amount for ${inst.label}`}
                            value={allocInputs[inst.id] ?? ""}
                            onChange={(e) =>
                              setAllocInputs((prev) => ({ ...prev, [inst.id]: e.target.value }))
                            }
                          />
                          <button
                            type="button"
                            className="btn-secondary shrink-0 px-2 py-1.5 text-xs"
                            onClick={() =>
                              setAllocInputs((prev) => ({
                                ...prev,
                                [inst.id]: minorToRupeesInput(inst.outstandingMinor),
                              }))
                            }
                          >
                            Max
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        <div className="grid gap-3 sm:grid-cols-2">
          <label>
            <span className="label">Payment method</span>
            <select className="input" value={method} onChange={(e) => setMethod(e.target.value)}>
              {PAYMENT_METHODS.map((m) => (
                <option key={m.value} value={m.value}>
                  {m.label}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label">Payment date</span>
            <input
              type="date"
              className="input"
              max={todayKolkata()}
              value={paidOn}
              onChange={(e) => setPaidOn(e.target.value)}
              required
            />
          </label>
          <label>
            <span className="label">
              Transaction / cheque reference{" "}
              {requiresRef ? <span className="text-rose-500">*</span> : "(optional)"}
            </span>
            <input
              className="input"
              maxLength={100}
              required={requiresRef}
              placeholder={requiresRef ? "UTR, cheque #, or reference ID" : "Optional receipt ref"}
              value={reference}
              onChange={(e) => setReference(e.target.value)}
            />
          </label>
          <label>
            <span className="label">Remarks (optional)</span>
            <input
              className="input"
              maxLength={500}
              placeholder="Internal note"
              value={remarks}
              onChange={(e) => setRemarks(e.target.value)}
            />
          </label>
        </div>

        {method === "CHEQUE" && (
          <div className="fee-alert-warning rounded-xl p-3 text-xs leading-relaxed">
            Cheque payments are recorded with status <strong>Pending clearance</strong>. Student
            balances and PDF receipts are finalized only after you confirm cheque clearance.
          </div>
        )}

        <div className="fee-subpanel flex flex-wrap items-center justify-between gap-3 px-4 py-3">
          <span className="text-sm text-[var(--muted)]">Total payment amount</span>
          <strong className="text-lg tabular-nums text-[var(--text)]">
            {formatInrMinor(parsedAllocations.totalMinor)}
          </strong>
        </div>

        <div className="flex flex-wrap justify-end gap-2 border-t border-[var(--line)] pt-4">
          <button type="button" className="btn-secondary" disabled={busy} onClick={onClose}>
            Cancel
          </button>
          <button
            type="submit"
            className="btn-primary"
            disabled={busy || parsedAllocations.totalMinor <= 0}
          >
            {busy
              ? "Recording…"
              : method === "CHEQUE"
                ? "Record pending cheque"
                : "Record confirmed payment"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

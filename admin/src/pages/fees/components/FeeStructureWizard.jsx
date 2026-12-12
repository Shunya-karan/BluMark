import { useMemo, useState } from "react";
import { AlertTriangle, Check, Plus, Trash2 } from "lucide-react";
import Modal from "../../../components/common/Modal";
import { feeService } from "../../../services/feeService";
import {
  addDaysIso,
  distributeInstallments,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
  minorToRupeesInput,
  rupeesToMinor,
  todayKolkata,
} from "../utils/feeFormatters";

const STEPS = [
  { id: 1, label: "Basic info" },
  { id: 2, label: "Fee components" },
  { id: 3, label: "Installments" },
  { id: 4, label: "Review & save" },
];

const makeItem = (categoryId = "") => ({
  key: crypto.randomUUID(),
  categoryId,
  label: "",
  amount: "",
  mandatory: true,
});

const makeInstallment = (label = "", dueOn = "", amount = "") => ({
  key: crypto.randomUUID(),
  label,
  dueOn,
  amount,
});

export default function FeeStructureWizard({ classes = [], categories = [], onCreated, onClose }) {
  const activeCategories = useMemo(
    () => categories.filter((c) => c.active !== false),
    [categories]
  );
  const [step, setStep] = useState(1);
  const [name, setName] = useState("");
  const [classId, setClassId] = useState("");
  const [effectiveOn, setEffectiveOn] = useState(todayKolkata());
  const [description, setDescription] = useState("");
  const [items, setItems] = useState(() => [makeItem(activeCategories[0]?.id || "")]);
  const [schedule, setSchedule] = useState(() => [
    makeInstallment("Installment 1", todayKolkata(), ""),
  ]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [confirmDiscard, setConfirmDiscard] = useState(false);

  const selectedClass = classes.find((c) => c.id === classId);

  const isDirty = Boolean(
    name.trim() ||
      classId ||
      description.trim() ||
      items.some((i) => i.label.trim() || i.amount.trim()) ||
      schedule.some((s) => s.amount.trim())
  );

  const parsedItems = useMemo(() => {
    let totalMinor = 0;
    let valid = items.length > 0;
    const mapped = items.map((item) => {
      try {
        const amt = rupeesToMinor(item.amount);
        totalMinor += amt;
        if (!item.categoryId || !item.label.trim()) valid = false;
        return { ...item, amountMinor: amt, valid: Boolean(item.categoryId && item.label.trim()) };
      } catch {
        valid = false;
        return { ...item, amountMinor: 0, valid: false };
      }
    });
    return { mapped, totalMinor, valid };
  }, [items]);

  const parsedSchedule = useMemo(() => {
    let totalMinor = 0;
    let valid = schedule.length > 0;
    const mapped = schedule.map((entry) => {
      try {
        const amt = rupeesToMinor(entry.amount);
        totalMinor += amt;
        if (!entry.label.trim() || !entry.dueOn) valid = false;
        return { ...entry, amountMinor: amt };
      } catch {
        valid = false;
        return { ...entry, amountMinor: 0 };
      }
    });
    return { mapped, totalMinor, valid };
  }, [schedule]);

  const scheduleVariance = parsedItems.totalMinor - parsedSchedule.totalMinor;

  function handleRequestClose() {
    if (busy) return;
    if (isDirty && !confirmDiscard) {
      setConfirmDiscard(true);
      return;
    }
    onClose();
  }

  function applyPreset(count) {
    setError("");
    const total = parsedItems.totalMinor;
    const baseDate = effectiveOn || todayKolkata();
    const amounts = total > 0 ? distributeInstallments(total, count) : Array(count).fill(0);
    const intervalDays = count === 1 ? 0 : count === 2 ? 150 : count === 4 ? 90 : 30;
    const labels =
      count === 1
        ? ["Full Payment"]
        : count === 2
          ? ["Term 1", "Term 2"]
          : count === 4
            ? ["Quarter 1", "Quarter 2", "Quarter 3", "Quarter 4"]
            : Array.from({ length: count }, (_, idx) => `Month ${idx + 1}`);

    setSchedule(
      Array.from({ length: count }, (_, idx) =>
        makeInstallment(
          labels[idx],
          addDaysIso(baseDate, idx * intervalDays),
          amounts[idx] > 0 ? minorToRupeesInput(amounts[idx]) : ""
        )
      )
    );
  }

  function autoBalanceLast() {
    if (schedule.length === 0) return;
    const prefixTotal = parsedSchedule.mapped
      .slice(0, -1)
      .reduce((acc, row) => acc + row.amountMinor, 0);
    const needed = parsedItems.totalMinor - prefixTotal;
    if (needed <= 0) {
      setError("Preceding installments already equal or exceed the components total.");
      return;
    }
    setError("");
    setSchedule((prev) =>
      prev.map((row, idx) =>
        idx === prev.length - 1 ? { ...row, amount: minorToRupeesInput(needed) } : row
      )
    );
  }

  function validateStep(targetStep) {
    setError("");
    if (targetStep === 1) {
      if (!name.trim()) {
        setError("Enter a fee structure name.");
        return false;
      }
      if (!classId) {
        setError("Select a class for this fee structure.");
        return false;
      }
      if (!effectiveOn) {
        setError("Select an effective date.");
        return false;
      }
      return true;
    }
    if (targetStep === 2) {
      if (activeCategories.length === 0) {
        setError("Create at least one active fee category before creating a structure.");
        return false;
      }
      if (items.length === 0) {
        setError("Add at least one fee component.");
        return false;
      }
      for (let i = 0; i < items.length; i++) {
        const row = items[i];
        if (!row.categoryId) {
          setError(`Select a category for component #${i + 1}.`);
          return false;
        }
        if (!row.label.trim()) {
          setError(`Enter a description for component #${i + 1}.`);
          return false;
        }
        try {
          rupeesToMinor(row.amount);
        } catch (err) {
          setError(`Component #${i + 1}: ${err.message}`);
          return false;
        }
      }
      if (parsedItems.totalMinor > 2_147_483_647) {
        setError("Total structure amount exceeds the maximum permitted limit.");
        return false;
      }
      return true;
    }
    if (targetStep === 3) {
      if (schedule.length === 0) {
        setError("Add at least one installment.");
        return false;
      }
      for (let i = 0; i < schedule.length; i++) {
        const row = schedule[i];
        if (!row.label.trim()) {
          setError(`Enter a label for installment #${i + 1}.`);
          return false;
        }
        if (!row.dueOn) {
          setError(`Select a due date for installment #${i + 1}.`);
          return false;
        }
        if (row.dueOn < effectiveOn) {
          setError(`Installment #${i + 1} due date cannot be earlier than the effective date.`);
          return false;
        }
        if (i > 0 && row.dueOn < schedule[i - 1].dueOn) {
          setError(`Installment #${i + 1} due date cannot precede installment #${i}.`);
          return false;
        }
        try {
          rupeesToMinor(row.amount);
        } catch (err) {
          setError(`Installment #${i + 1}: ${err.message}`);
          return false;
        }
      }
      if (parsedSchedule.totalMinor !== parsedItems.totalMinor) {
        setError(
          `Installment total (${formatInrMinor(parsedSchedule.totalMinor)}) must match component total (${formatInrMinor(parsedItems.totalMinor)}).`
        );
        return false;
      }
      return true;
    }
    return true;
  }

  function goNext() {
    if (!validateStep(step)) return;
    if (step === 2 && schedule.length === 1 && !schedule[0].amount.trim()) {
      setSchedule([
        {
          ...schedule[0],
          dueOn: schedule[0].dueOn < effectiveOn ? effectiveOn : schedule[0].dueOn,
          amount: minorToRupeesInput(parsedItems.totalMinor),
        },
      ]);
    }
    setStep((s) => Math.min(4, s + 1));
  }

  async function handleSubmit(publishAfterCreate) {
    if (!validateStep(1) || !validateStep(2) || !validateStep(3)) return;
    setBusy(true);
    setError("");
    try {
      const payload = {
        classId,
        name: name.trim(),
        ...(description.trim() ? { description: description.trim() } : {}),
        effectiveOn,
        items: parsedItems.mapped.map((item) => ({
          categoryId: item.categoryId,
          label: item.label.trim(),
          amountMinor: item.amountMinor,
          mandatory: Boolean(item.mandatory),
        })),
        schedule: parsedSchedule.mapped.map((entry) => ({
          label: entry.label.trim(),
          dueOn: entry.dueOn,
          amountMinor: entry.amountMinor,
        })),
      };
      const createdRes = await feeService.createStructure(payload);
      const created = createdRes?.data;
      if (publishAfterCreate && created?.id) {
        await feeService.publishStructure(created.id);
      }
      onCreated?.({
        structure: created,
        published: publishAfterCreate,
      });
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal
      title="Create fee structure"
      subtitle="Define fee components and an installment schedule for a class."
      size="xl"
      closeDisabled={busy}
      onClose={handleRequestClose}
    >
      <div className="space-y-5">
        <ol className="grid grid-cols-2 gap-2 sm:grid-cols-4" aria-label="Wizard steps">
          {STEPS.map((item) => {
            const done = step > item.id;
            const current = step === item.id;
            return (
              <li
                key={item.id}
                className={`flex items-center gap-2 rounded-xl border px-3 py-2 text-xs font-semibold ${
                  current
                    ? "border-[var(--primary)] bg-[var(--raised)] text-[var(--text)]"
                    : done
                      ? "border-emerald-500/40 bg-emerald-500/10 text-[var(--text)]"
                      : "border-[var(--line)] text-[var(--muted)]"
                }`}
              >
                <span
                  className={`grid h-5 w-5 shrink-0 place-items-center rounded-full text-[11px] ${
                    current
                      ? "bg-[var(--primary)] text-white"
                      : done
                        ? "bg-emerald-600 text-white"
                        : "border border-[var(--line)]"
                  }`}
                >
                  {done ? <Check size={12} /> : item.id}
                </span>
                <span className="truncate">{item.label}</span>
              </li>
            );
          })}
        </ol>

        {confirmDiscard && (
          <div className="fee-alert-warning flex flex-wrap items-center justify-between gap-3 rounded-xl p-3 text-sm">
            <span>You have unsaved fee structure changes. Discard this draft?</span>
            <div className="flex gap-2">
              <button
                type="button"
                className="btn-secondary px-3 py-1.5 text-xs"
                onClick={() => setConfirmDiscard(false)}
              >
                Keep editing
              </button>
              <button
                type="button"
                className="btn bg-rose-600 px-3 py-1.5 text-xs text-white hover:bg-rose-700"
                onClick={onClose}
              >
                Discard
              </button>
            </div>
          </div>
        )}

        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}

        {step === 1 && (
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="sm:col-span-2">
              <span className="label">Structure name</span>
              <input
                className="input"
                maxLength={120}
                placeholder="e.g., Grade 10 Annual Tuition 2026–27"
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
              />
            </label>
            <label>
              <span className="label">Class</span>
              <select
                className="input"
                value={classId}
                onChange={(e) => setClassId(e.target.value)}
                required
              >
                <option value="">Select a class</option>
                {classes.map((c) => (
                  <option key={c.id} value={c.id}>
                    {[c.name, c.division].filter(Boolean).join(" ")} · {c.academicYear}
                  </option>
                ))}
              </select>
            </label>
            <label>
              <span className="label">Effective date</span>
              <input
                type="date"
                className="input"
                value={effectiveOn}
                onChange={(e) => setEffectiveOn(e.target.value)}
                required
              />
            </label>
            {selectedClass && (
              <div className="fee-subpanel flex items-center justify-between px-4 py-3 text-sm sm:col-span-2">
                <span className="text-[var(--muted)]">Derived academic year</span>
                <strong className="text-[var(--text)]">{selectedClass.academicYear}</strong>
              </div>
            )}
            <label className="sm:col-span-2">
              <span className="label">Description (optional)</span>
              <textarea
                rows={3}
                maxLength={1000}
                className="input"
                placeholder="Notes visible on structure details (optional)"
                value={description}
                onChange={(e) => setDescription(e.target.value)}
              />
            </label>
          </div>
        )}

        {step === 2 && (
          <div className="space-y-4">
            {activeCategories.length === 0 && (
              <div className="fee-alert-warning flex items-center gap-2 rounded-xl p-3 text-sm">
                <AlertTriangle size={18} className="shrink-0" />
                <span>No active fee categories found. Create a fee category first.</span>
              </div>
            )}
            <div className="space-y-3">
              {items.map((item, idx) => (
                <div
                  key={item.key}
                  className="fee-subpanel grid gap-3 p-3.5 sm:grid-cols-[12rem_minmax(0,1fr)_9rem_auto]"
                >
                  <label>
                    <span className="label text-xs">Category</span>
                    <select
                      className="input"
                      value={item.categoryId}
                      onChange={(e) =>
                        setItems((prev) =>
                          prev.map((row) =>
                            row.key === item.key ? { ...row, categoryId: e.target.value } : row
                          )
                        )
                      }
                    >
                      <option value="">Select category</option>
                      {activeCategories.map((c) => (
                        <option key={c.id} value={c.id}>
                          {c.name}
                        </option>
                      ))}
                    </select>
                  </label>
                  <label>
                    <span className="label text-xs">Component description</span>
                    <input
                      className="input"
                      maxLength={160}
                      placeholder={`Component #${idx + 1} label`}
                      value={item.label}
                      onChange={(e) =>
                        setItems((prev) =>
                          prev.map((row) =>
                            row.key === item.key ? { ...row, label: e.target.value } : row
                          )
                        )
                      }
                    />
                  </label>
                  <label>
                    <span className="label text-xs">Amount (₹)</span>
                    <input
                      className="input tabular-nums"
                      inputMode="decimal"
                      placeholder="0.00"
                      value={item.amount}
                      onChange={(e) =>
                        setItems((prev) =>
                          prev.map((row) =>
                            row.key === item.key ? { ...row, amount: e.target.value } : row
                          )
                        )
                      }
                    />
                  </label>
                  <div className="flex items-end justify-between gap-3 sm:flex-col sm:items-end sm:justify-between">
                    <label className="inline-flex items-center gap-1.5 text-xs font-medium">
                      <input
                        type="checkbox"
                        checked={item.mandatory}
                        onChange={(e) =>
                          setItems((prev) =>
                            prev.map((row) =>
                              row.key === item.key ? { ...row, mandatory: e.target.checked } : row
                            )
                          )
                        }
                      />
                      Mandatory
                    </label>
                    {items.length > 1 && (
                      <button
                        type="button"
                        aria-label={`Remove component ${idx + 1}`}
                        className="rounded-lg p-1.5 text-rose-500 hover:bg-rose-500/10"
                        onClick={() => setItems((prev) => prev.filter((r) => r.key !== item.key))}
                      >
                        <Trash2 size={16} />
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3">
              <button
                type="button"
                className="btn-secondary text-xs"
                disabled={items.length >= 25}
                onClick={() =>
                  setItems((prev) => [...prev, makeItem(activeCategories[0]?.id || "")])
                }
              >
                <Plus size={15} />
                Add component ({items.length}/25)
              </button>
              <div className="fee-subpanel px-4 py-2 text-sm">
                <span className="text-[var(--muted)]">Components total: </span>
                <strong className="tabular-nums text-[var(--text)]">
                  {formatInrMinor(parsedItems.totalMinor)}
                </strong>
              </div>
            </div>
          </div>
        )}

        {step === 3 && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-2">
                <span className="text-xs font-semibold uppercase tracking-wide text-[var(--muted)]">
                  Quick split:
                </span>
                {[
                  [1, "Full (1)"],
                  [2, "Semester (2)"],
                  [4, "Quarterly (4)"],
                  [12, "Monthly (12)"],
                ].map(([count, text]) => (
                  <button
                    key={count}
                    type="button"
                    className="btn-secondary px-2.5 py-1.5 text-xs"
                    onClick={() => applyPreset(count)}
                  >
                    {text}
                  </button>
                ))}
              </div>
              <div className="flex items-center gap-2 text-xs">
                <span className="text-[var(--muted)]">Target total:</span>
                <strong className="tabular-nums">{formatInrMinor(parsedItems.totalMinor)}</strong>
              </div>
            </div>

            <div className="space-y-2.5">
              {schedule.map((entry, idx) => (
                <div
                  key={entry.key}
                  className="fee-subpanel grid gap-3 p-3 sm:grid-cols-[minmax(0,1fr)_11rem_10rem_auto]"
                >
                  <label>
                    <span className="label text-xs">Installment {idx + 1} label</span>
                    <input
                      className="input"
                      maxLength={120}
                      value={entry.label}
                      onChange={(e) =>
                        setSchedule((prev) =>
                          prev.map((row) =>
                            row.key === entry.key ? { ...row, label: e.target.value } : row
                          )
                        )
                      }
                    />
                  </label>
                  <label>
                    <span className="label text-xs">Due date</span>
                    <input
                      type="date"
                      className="input"
                      min={idx === 0 ? effectiveOn : schedule[idx - 1].dueOn || effectiveOn}
                      value={entry.dueOn}
                      onChange={(e) =>
                        setSchedule((prev) =>
                          prev.map((row) =>
                            row.key === entry.key ? { ...row, dueOn: e.target.value } : row
                          )
                        )
                      }
                    />
                  </label>
                  <label>
                    <span className="label text-xs">Amount (₹)</span>
                    <input
                      className="input tabular-nums"
                      inputMode="decimal"
                      placeholder="0.00"
                      value={entry.amount}
                      onChange={(e) =>
                        setSchedule((prev) =>
                          prev.map((row) =>
                            row.key === entry.key ? { ...row, amount: e.target.value } : row
                          )
                        )
                      }
                    />
                  </label>
                  <div className="flex items-end justify-end">
                    {schedule.length > 1 && (
                      <button
                        type="button"
                        aria-label={`Remove installment ${idx + 1}`}
                        className="rounded-lg p-2 text-rose-500 hover:bg-rose-500/10"
                        onClick={() =>
                          setSchedule((prev) => prev.filter((r) => r.key !== entry.key))
                        }
                      >
                        <Trash2 size={16} />
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3">
              <button
                type="button"
                className="btn-secondary text-xs"
                disabled={schedule.length >= 24}
                onClick={() =>
                  setSchedule((prev) => [
                    ...prev,
                    makeInstallment(
                      `Installment ${prev.length + 1}`,
                      prev[prev.length - 1]?.dueOn || effectiveOn,
                      ""
                    ),
                  ])
                }
              >
                <Plus size={15} />
                Add installment ({schedule.length}/24)
              </button>

              <div className="flex flex-wrap items-center gap-3">
                <span
                  className={`fee-badge ${
                    scheduleVariance === 0 ? "fee-badge-success" : "fee-badge-warning"
                  }`}
                >
                  {scheduleVariance === 0
                    ? `Balanced (${formatInrMinor(parsedSchedule.totalMinor)})`
                    : `Difference: ${formatInrMinor(Math.abs(scheduleVariance))}`}
                </span>
                {scheduleVariance !== 0 && (
                  <button
                    type="button"
                    className="btn-secondary px-3 py-1.5 text-xs"
                    onClick={autoBalanceLast}
                  >
                    Auto-balance last
                  </button>
                )}
              </div>
            </div>
          </div>
        )}

        {step === 4 && (
          <div className="space-y-4">
            <div className="fee-subpanel grid gap-3 p-4 text-sm sm:grid-cols-2 lg:grid-cols-4">
              <div>
                <p className="text-xs text-[var(--muted)]">Structure</p>
                <strong className="text-[var(--text)]">{name}</strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Class & Year</p>
                <strong className="text-[var(--text)]">
                  {[selectedClass?.name, selectedClass?.division].filter(Boolean).join(" ")} ·{" "}
                  {selectedClass?.academicYear}
                </strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Effective date</p>
                <strong className="text-[var(--text)]">{formatCalendarDate(effectiveOn)}</strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Total structure value</p>
                <strong className="tabular-nums text-[var(--text)]">
                  {formatInrMinor(parsedItems.totalMinor)}
                </strong>
              </div>
            </div>

            <div className="grid gap-4 lg:grid-cols-2">
              <div className="fee-subpanel p-4">
                <h3 className="mb-2 text-sm font-semibold">
                  Components ({parsedItems.mapped.length})
                </h3>
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {parsedItems.mapped.map((item) => {
                    const cat = categories.find((c) => c.id === item.categoryId);
                    return (
                      <li key={item.key} className="flex items-center justify-between gap-2 py-2">
                        <div>
                          <div className="font-medium">{item.label}</div>
                          <div className="text-xs text-[var(--muted)]">
                            {cat?.name || "Category"} · {item.mandatory ? "Mandatory" : "Optional"}
                          </div>
                        </div>
                        <strong className="tabular-nums">{formatInrMinor(item.amountMinor)}</strong>
                      </li>
                    );
                  })}
                </ul>
              </div>

              <div className="fee-subpanel p-4">
                <h3 className="mb-2 text-sm font-semibold">
                  Installment schedule ({parsedSchedule.mapped.length})
                </h3>
                <ul className="divide-y divide-[var(--line)] text-sm">
                  {parsedSchedule.mapped.map((entry, idx) => (
                    <li key={entry.key} className="flex items-center justify-between gap-2 py-2">
                      <div>
                        <div className="font-medium">
                          {idx + 1}. {entry.label}
                        </div>
                        <div className="text-xs text-[var(--muted)]">
                          Due {formatCalendarDate(entry.dueOn)}
                        </div>
                      </div>
                      <strong className="tabular-nums">{formatInrMinor(entry.amountMinor)}</strong>
                    </li>
                  ))}
                </ul>
              </div>
            </div>
          </div>
        )}

        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-[var(--line)] pt-4">
          <button
            type="button"
            className="btn-secondary"
            disabled={busy}
            onClick={step === 1 ? handleRequestClose : () => setStep((s) => s - 1)}
          >
            {step === 1 ? "Cancel" : "Back"}
          </button>

          {step < 4 ? (
            <button type="button" className="btn-primary" onClick={goNext}>
              Continue
            </button>
          ) : (
            <div className="flex flex-wrap gap-2">
              <button
                type="button"
                className="btn-secondary"
                disabled={busy}
                onClick={() => handleSubmit(false)}
              >
                {busy ? "Saving…" : "Save as Draft"}
              </button>
              <button
                type="button"
                className="btn-primary"
                disabled={busy}
                onClick={() => handleSubmit(true)}
              >
                {busy ? "Publishing…" : "Create & Publish"}
              </button>
            </div>
          )}
        </div>
      </div>
    </Modal>
  );
}

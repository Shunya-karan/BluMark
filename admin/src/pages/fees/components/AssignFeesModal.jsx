import { useEffect, useMemo, useState } from "react";
import { CheckCircle2, Search, Users } from "lucide-react";
import Modal from "../../../components/common/Modal";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatInrMinor } from "../utils/feeFormatters";
import FeeBadge from "./FeeBadge";
import FeePagination from "./FeePagination";

const MAX_BATCH = 100;

export default function AssignFeesModal({
  structures = [],
  initialStructureId = "",
  onAssigned,
  onClose,
}) {
  const publishedStructures = useMemo(
    () => structures.filter((s) => s.status === "PUBLISHED"),
    [structures]
  );
  const [step, setStep] = useState(initialStructureId ? 2 : 1);
  const [structureId, setStructureId] = useState(
    initialStructureId || publishedStructures[0]?.id || ""
  );
  const [searchInput, setSearchInput] = useState("");
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [studentPage, setStudentPage] = useState(null);
  const [loadingStudents, setLoadingStudents] = useState(false);
  const [selectedIds, setSelectedIds] = useState(() => new Set());
  const [preview, setPreview] = useState(null);
  const [result, setResult] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const selectedStructure = publishedStructures.find((s) => s.id === structureId);

  useEffect(() => {
    const timer = setTimeout(() => {
      setSearch(searchInput.trim());
      setPage(1);
    }, 250);
    return () => clearTimeout(timer);
  }, [searchInput]);

  useEffect(() => {
    if (!structureId || step !== 2) return;
    const controller = new AbortController();
    setLoadingStudents(true);
    setError("");
    feeService
      .structureStudents(structureId, { search, page, limit: 25 }, { signal: controller.signal })
      .then((res) => {
        setStudentPage(res.data);
      })
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoadingStudents(false));
    return () => controller.abort();
  }, [structureId, search, page, step]);

  function toggleStudent(studentId) {
    setError("");
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(studentId)) {
        next.delete(studentId);
      } else {
        if (next.size >= MAX_BATCH) {
          setError(`You can assign up to ${MAX_BATCH} students in a single batch.`);
          return prev;
        }
        next.add(studentId);
      }
      return next;
    });
  }

  function selectEligibleOnPage() {
    if (!studentPage?.students) return;
    setError("");
    setSelectedIds((prev) => {
      const next = new Set(prev);
      for (const row of studentPage.students) {
        if (row.alreadyAssigned) continue;
        if (next.size >= MAX_BATCH) break;
        next.add(row.studentId);
      }
      return next;
    });
  }

  async function loadPreview() {
    if (selectedIds.size === 0) {
      setError("Select at least one eligible student.");
      return;
    }
    setBusy(true);
    setError("");
    try {
      const res = await feeService.previewAssignment({
        structureId,
        studentIds: [...selectedIds],
      });
      setPreview(res.data);
      setStep(3);
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  async function executeAssign() {
    setBusy(true);
    setError("");
    try {
      const res = await feeService.assignFees({
        structureId,
        studentIds: [...selectedIds],
      });
      setResult(res.data);
      setStep(4);
      onAssigned?.(res.data);
    } catch (err) {
      setError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal
      title="Assign fees to students"
      subtitle="Select a published structure, choose eligible students, and preview the receivable impact."
      size="xl"
      closeDisabled={busy}
      onClose={onClose}
    >
      <div className="space-y-5">
        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}

        {step === 1 && (
          <div className="space-y-3">
            {publishedStructures.length === 0 ? (
              <div className="fee-alert-warning rounded-xl p-4 text-sm">
                No published fee structures are available. Publish a draft fee structure first.
              </div>
            ) : (
              <div className="grid gap-3 sm:grid-cols-2">
                {publishedStructures.map((s) => {
                  const active = s.id === structureId;
                  return (
                    <button
                      type="button"
                      key={s.id}
                      onClick={() => {
                        setStructureId(s.id);
                        setSelectedIds(new Set());
                        setPage(1);
                      }}
                      className={`fee-subpanel flex flex-col gap-2 p-4 text-left transition ${
                        active ? "ring-2 ring-[var(--primary)]" : ""
                      }`}
                    >
                      <div className="flex items-start justify-between gap-2">
                        <strong className="text-sm text-[var(--text)]">{s.name}</strong>
                        <FeeBadge status="PUBLISHED" />
                      </div>
                      <div className="text-xs text-[var(--muted)]">
                        {s.className || "Class"} · {s.academicYear} · {s.schedule?.length || 0}{" "}
                        installments
                      </div>
                      <div className="flex items-center justify-between pt-1 text-sm">
                        <span className="text-xs text-[var(--muted)]">
                          {s.assignmentCount ?? 0} assigned
                        </span>
                        <strong className="tabular-nums">
                          {formatInrMinor(s.totalMinor || 0)}
                        </strong>
                      </div>
                    </button>
                  );
                })}
              </div>
            )}
          </div>
        )}

        {step === 2 && (
          <div className="space-y-4">
            {selectedStructure && (
              <div className="fee-subpanel flex flex-wrap items-center justify-between gap-2 px-4 py-3 text-sm">
                <div>
                  <strong>{selectedStructure.name}</strong>
                  <span className="ml-2 text-xs text-[var(--muted)]">
                    {selectedStructure.className} · {selectedStructure.academicYear}
                  </span>
                </div>
                <strong className="tabular-nums">
                  {formatInrMinor(selectedStructure.totalMinor || 0)} / student
                </strong>
              </div>
            )}

            <div className="flex flex-wrap items-center justify-between gap-3">
              <div className="relative min-w-[16rem] flex-1">
                <Search
                  size={16}
                  className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[var(--muted)]"
                />
                <input
                  className="input pl-9"
                  placeholder="Search by student name, number, or email…"
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                />
              </div>
              <div className="flex flex-wrap items-center gap-2 text-xs">
                <span className="fee-badge fee-badge-info">
                  <Users size={13} />
                  {selectedIds.size} / {MAX_BATCH} selected
                </span>
                <button
                  type="button"
                  className="btn-secondary px-3 py-1.5 text-xs"
                  onClick={selectEligibleOnPage}
                  disabled={!studentPage?.students?.some((s) => !s.alreadyAssigned)}
                >
                  Select eligible on page
                </button>
                {selectedIds.size > 0 && (
                  <button
                    type="button"
                    className="btn-secondary px-3 py-1.5 text-xs"
                    onClick={() => setSelectedIds(new Set())}
                  >
                    Clear
                  </button>
                )}
              </div>
            </div>

            {studentPage && (
              <p className="text-xs text-[var(--muted)]">
                Eligible students in class: <strong>{studentPage.totalEligibleInClass}</strong> ·
                Already assigned: <strong>{studentPage.alreadyAssignedCount}</strong>
              </p>
            )}

            <div className="overflow-x-auto rounded-xl border border-[var(--line)]">
              <table className="min-w-full text-left text-sm">
                <thead>
                  <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                    <th className="w-10 px-3 py-2.5">Pick</th>
                    <th className="px-3 py-2.5">Student</th>
                    <th className="px-3 py-2.5">Student #</th>
                    <th className="px-3 py-2.5">Status</th>
                  </tr>
                </thead>
                <tbody>
                  {loadingStudents ? (
                    <tr>
                      <td colSpan={4} className="px-3 py-8 text-center text-[var(--muted)]">
                        Loading class roster…
                      </td>
                    </tr>
                  ) : studentPage?.students?.length ? (
                    studentPage.students.map((row) => {
                      const checked = selectedIds.has(row.studentId);
                      return (
                        <tr
                          key={row.studentId}
                          className="border-b border-[var(--line)] last:border-0"
                        >
                          <td className="px-3 py-2.5">
                            <input
                              type="checkbox"
                              disabled={row.alreadyAssigned}
                              checked={checked}
                              aria-label={`Select ${row.fullName}`}
                              onChange={() => toggleStudent(row.studentId)}
                            />
                          </td>
                          <td className="px-3 py-2.5">
                            <div className="font-medium text-[var(--text)]">{row.fullName}</div>
                            <div className="text-xs text-[var(--muted)]">{row.email}</div>
                          </td>
                          <td className="px-3 py-2.5 tabular-nums text-xs">
                            {row.studentNumber || "—"}
                          </td>
                          <td className="px-3 py-2.5">
                            {row.alreadyAssigned ? (
                              <FeeBadge status="ACTIVE" label="Already assigned" />
                            ) : (
                              <FeeBadge status="UPCOMING" label="Eligible" />
                            )}
                          </td>
                        </tr>
                      );
                    })
                  ) : (
                    <tr>
                      <td colSpan={4} className="px-3 py-8 text-center text-[var(--muted)]">
                        No active students match your search in this class.
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>

            {studentPage && (
              <FeePagination
                page={studentPage.page}
                limit={studentPage.limit}
                total={studentPage.total}
                hasMore={studentPage.hasMore}
                onPageChange={setPage}
              />
            )}
          </div>
        )}

        {step === 3 && preview && (
          <div className="space-y-4">
            <div className="fee-subpanel grid gap-4 p-4 sm:grid-cols-2 lg:grid-cols-4">
              <div>
                <p className="text-xs text-[var(--muted)]">Eligible to assign</p>
                <strong className="text-xl tabular-nums">{preview.eligible}</strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Already assigned (skipped)</p>
                <strong className="text-xl tabular-nums">{preview.alreadyAssigned}</strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Fee per student</p>
                <strong className="text-xl tabular-nums">
                  {formatInrMinor(preview.amountPerStudentMinor)}
                </strong>
              </div>
              <div>
                <p className="text-xs text-[var(--muted)]">Total receivable added</p>
                <strong className="text-xl tabular-nums text-[var(--primary)]">
                  {formatInrMinor(preview.totalMinor)}
                </strong>
              </div>
            </div>

            {preview.eligible === 0 ? (
              <div className="fee-alert-warning rounded-xl p-3 text-sm">
                All selected students are already assigned to this structure.
              </div>
            ) : (
              <div className="fee-alert-info rounded-xl p-3 text-sm">
                Assigning creates an immutable snapshot of{" "}
                <strong>{selectedStructure?.name}</strong> and sends an in-app notification to each
                newly assigned student.
              </div>
            )}
          </div>
        )}

        {step === 4 && result && (
          <div className="fee-alert-success flex items-start gap-3 rounded-xl p-4 text-sm">
            <CheckCircle2 size={20} className="mt-0.5 shrink-0" />
            <div>
              <strong className="block">Fee assignment complete</strong>
              <span>
                {result.assigned} student(s) assigned · {result.alreadyAssigned} skipped (already
                assigned).
              </span>
            </div>
          </div>
        )}

        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-[var(--line)] pt-4">
          {step < 4 ? (
            <>
              <button
                type="button"
                className="btn-secondary"
                disabled={busy}
                onClick={step === 1 ? onClose : () => setStep((s) => s - 1)}
              >
                {step === 1 ? "Cancel" : "Back"}
              </button>
              {step === 1 && (
                <button
                  type="button"
                  className="btn-primary"
                  disabled={!structureId}
                  onClick={() => setStep(2)}
                >
                  Select students
                </button>
              )}
              {step === 2 && (
                <button
                  type="button"
                  className="btn-primary"
                  disabled={busy || selectedIds.size === 0}
                  onClick={loadPreview}
                >
                  {busy ? "Calculating…" : `Preview (${selectedIds.size})`}
                </button>
              )}
              {step === 3 && (
                <button
                  type="button"
                  className="btn-primary"
                  disabled={busy || (preview?.eligible ?? 0) === 0}
                  onClick={executeAssign}
                >
                  {busy ? "Assigning…" : `Assign to ${preview?.eligible ?? 0} student(s)`}
                </button>
              )}
            </>
          ) : (
            <button type="button" className="btn-primary ml-auto" onClick={onClose}>
              Done
            </button>
          )}
        </div>
      </div>
    </Modal>
  );
}

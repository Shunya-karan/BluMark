import { useEffect, useState } from "react";
import { ArrowLeft, Send, UserPlus } from "lucide-react";
import { Link, useParams } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatCalendarDate, formatInrMinor } from "../utils/feeFormatters";
import AssignFeesModal from "../components/AssignFeesModal";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";

export default function FeeStructureDetailsPage() {
  const { id } = useParams();
  const [structure, setStructure] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [showPublish, setShowPublish] = useState(false);
  const [showAssign, setShowAssign] = useState(false);
  const [busy, setBusy] = useState(false);
  const [publishError, setPublishError] = useState("");

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .structure(id, { signal: controller.signal })
      .then((res) => setStructure(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [id, revision]);

  async function handlePublish() {
    setBusy(true);
    setPublishError("");
    try {
      await feeService.publishStructure(structure.id);
      setShowPublish(false);
      setFeedback({ success: `Fee structure "${structure.name}" published.` });
      setRevision((v) => v + 1);
    } catch (err) {
      setPublishError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <Link
          to="/fees/structures"
          className="inline-flex items-center gap-1.5 text-sm font-medium text-[var(--link)] hover:underline"
        >
          <ArrowLeft size={15} />
          Back to fee structures
        </Link>
      </div>

      <PageHeader
        title={structure?.name || "Fee structure details"}
        description={
          structure
            ? `${structure.className || "Class"} · ${structure.academicYear}`
            : "Inspect structure components, installment schedule, and assignments."
        }
        action={
          structure && (
            <div className="flex flex-wrap gap-2">
              {structure.status === "DRAFT" && (
                <button
                  type="button"
                  className="btn-primary"
                  onClick={() => {
                    setPublishError("");
                    setShowPublish(true);
                  }}
                >
                  <Send size={16} />
                  Publish structure
                </button>
              )}
              {structure.status === "PUBLISHED" && (
                <button type="button" className="btn-primary" onClick={() => setShowAssign(true)}>
                  <UserPlus size={16} />
                  Assign to students
                </button>
              )}
            </div>
          )
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      {error ? (
        <ErrorState message={error} />
      ) : loading || !structure ? (
        <Loading />
      ) : (
        <>
          <section className="card grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            <div>
              <p className="text-xs text-[var(--muted)]">Status</p>
              <div className="mt-1">
                <FeeBadge status={structure.status} />
              </div>
            </div>
            <div>
              <p className="text-xs text-[var(--muted)]">Total fee</p>
              <strong className="mt-1 block text-xl tabular-nums">
                {formatInrMinor(structure.totalMinor, structure.currency)}
              </strong>
            </div>
            <div>
              <p className="text-xs text-[var(--muted)]">Effective date</p>
              <strong className="mt-1 block">{formatCalendarDate(structure.effectiveOn)}</strong>
            </div>
            <div>
              <p className="text-xs text-[var(--muted)]">Assigned students</p>
              <strong className="mt-1 block tabular-nums">{structure.assignmentCount ?? 0}</strong>
            </div>
            <div>
              <p className="text-xs text-[var(--muted)]">Created by</p>
              <strong className="mt-1 block">{structure.creatorName || "Administrator"}</strong>
            </div>
            {structure.description && (
              <div className="border-t border-[var(--line)] pt-3 text-sm sm:col-span-2 lg:col-span-5">
                <p className="text-xs text-[var(--muted)]">Description</p>
                <p className="mt-0.5">{structure.description}</p>
              </div>
            )}
          </section>

          <div className="grid gap-5 lg:grid-cols-2">
            <section className="card">
              <h2 className="mb-3 font-bold">Fee components ({structure.items?.length || 0})</h2>
              <div className="overflow-x-auto">
                <table className="min-w-full text-left text-sm">
                  <thead>
                    <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                      <th className="px-3 py-2">Component</th>
                      <th className="px-3 py-2">Category</th>
                      <th className="px-3 py-2">Type</th>
                      <th className="px-3 py-2 text-right">Amount</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(structure.items || []).map((item) => (
                      <tr key={item.id} className="border-b border-[var(--line)] last:border-0">
                        <td className="px-3 py-2.5 font-medium">{item.label}</td>
                        <td className="px-3 py-2.5 text-xs text-[var(--muted)]">
                          {item.category?.name || "—"}
                        </td>
                        <td className="px-3 py-2.5">
                          <FeeBadge
                            status={item.mandatory ? "ACTIVE" : "UPCOMING"}
                            label={item.mandatory ? "Mandatory" : "Optional"}
                          />
                        </td>
                        <td className="px-3 py-2.5 text-right font-semibold tabular-nums">
                          {formatInrMinor(item.amountMinor, structure.currency)}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </section>

            <section className="card">
              <h2 className="mb-3 font-bold">
                Installment schedule ({structure.schedule?.length || 0})
              </h2>
              <div className="overflow-x-auto">
                <table className="min-w-full text-left text-sm">
                  <thead>
                    <tr className="border-b border-[var(--line)] text-xs uppercase text-[var(--muted)]">
                      <th className="px-3 py-2">#</th>
                      <th className="px-3 py-2">Installment</th>
                      <th className="px-3 py-2">Due date</th>
                      <th className="px-3 py-2 text-right">Amount</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(structure.schedule || []).map((entry) => (
                      <tr key={entry.id} className="border-b border-[var(--line)] last:border-0">
                        <td className="px-3 py-2.5 text-xs text-[var(--muted)]">
                          {entry.position}
                        </td>
                        <td className="px-3 py-2.5 font-medium">{entry.label}</td>
                        <td className="px-3 py-2.5 text-xs">{formatCalendarDate(entry.dueOn)}</td>
                        <td className="px-3 py-2.5 text-right font-semibold tabular-nums">
                          {formatInrMinor(entry.amountMinor, structure.currency)}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </section>
          </div>
        </>
      )}

      {showPublish && structure && (
        <FeeConfirmDialog
          title="Publish fee structure"
          description={`Publish "${structure.name}" so it can be assigned to students?`}
          confirmLabel="Publish"
          busy={busy}
          error={publishError}
          onConfirm={handlePublish}
          onClose={() => setShowPublish(false)}
        />
      )}

      {showAssign && structure && (
        <AssignFeesModal
          structures={[structure]}
          initialStructureId={structure.id}
          onClose={() => setShowAssign(false)}
          onAssigned={(res) => {
            setFeedback({
              success: `Assigned fees to ${res.assigned} student(s) (${res.alreadyAssigned} already assigned).`,
            });
            setRevision((v) => v + 1);
          }}
        />
      )}
    </div>
  );
}

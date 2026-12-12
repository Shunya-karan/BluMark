import { useEffect, useState } from "react";
import { Eye, FilePlus2, Search, Send, UserPlus } from "lucide-react";
import { Link } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatCalendarDate, formatInrMinor } from "../utils/feeFormatters";
import AssignFeesModal from "../components/AssignFeesModal";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeeStructureWizard from "../components/FeeStructureWizard";

export default function FeeStructuresPage() {
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({ search: "", classId: "", academicYear: "", status: "" });
  const [structures, setStructures] = useState([]);
  const [classes, setClasses] = useState([]);
  const [categories, setCategories] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [showCreate, setShowCreate] = useState(false);
  const [assignTargetId, setAssignTargetId] = useState(null);
  const [publishTarget, setPublishTarget] = useState(null);
  const [actionBusy, setActionBusy] = useState(false);
  const [actionError, setActionError] = useState("");

  useEffect(() => {
    const t = setTimeout(() => {
      setFilters((f) => ({ ...f, search: searchInput.trim() }));
    }, 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  useEffect(() => {
    Promise.all([adminService.classes.list(), feeService.categories()])
      .then(([clsRes, catRes]) => {
        setClasses(clsRes?.data?.classes ?? clsRes?.data ?? []);
        setCategories(catRes?.data ?? []);
      })
      .catch(() => {});
  }, [revision]);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .structures(filters, { signal: controller.signal })
      .then((res) => setStructures(res.data || []))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters, revision]);

  async function handlePublish() {
    if (!publishTarget) return;
    setActionBusy(true);
    setActionError("");
    try {
      await feeService.publishStructure(publishTarget.id);
      setFeedback({ success: `Fee structure "${publishTarget.name}" is now published.` });
      setPublishTarget(null);
      setRevision((v) => v + 1);
    } catch (err) {
      setActionError(feeErrorMessage(err));
    } finally {
      setActionBusy(false);
    }
  }

  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Fee structures"
        description="Build class fee templates, publish drafts, and assign them to enrolled students."
        action={
          <button type="button" className="btn-primary" onClick={() => setShowCreate(true)}>
            <FilePlus2 size={16} />
            Create structure
          </button>
        }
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
                placeholder="Name or class…"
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
          <label>
            <span className="label text-xs">Academic year</span>
            <select
              className="input"
              value={filters.academicYear}
              onChange={(e) => setFilters((f) => ({ ...f, academicYear: e.target.value }))}
            >
              <option value="">All years</option>
              {years.map((yr) => (
                <option key={yr} value={yr}>
                  {yr}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label text-xs">Status</span>
            <select
              className="input"
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value }))}
            >
              <option value="">All statuses</option>
              <option value="DRAFT">Draft</option>
              <option value="PUBLISHED">Published</option>
              <option value="ARCHIVED">Archived</option>
            </select>
          </label>
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading ? (
          <Loading />
        ) : (
          <SimpleTable
            rows={structures}
            empty="No fee structures match your filters."
            columns={[
              {
                label: "Structure",
                render: (r) => (
                  <div>
                    <Link
                      to={`/fees/structures/${r.id}`}
                      className="font-semibold text-[var(--link)] hover:underline"
                    >
                      {r.name}
                    </Link>
                    <div className="text-xs text-[var(--muted)]">
                      {r.items?.length || 0} components · {r.schedule?.length || 0} installments
                    </div>
                  </div>
                ),
              },
              {
                label: "Class & Year",
                render: (r) => (
                  <div>
                    <div>{r.className || "—"}</div>
                    <div className="text-xs text-[var(--muted)]">{r.academicYear}</div>
                  </div>
                ),
              },
              {
                label: "Total fee",
                render: (r) => (
                  <strong className="tabular-nums">
                    {formatInrMinor(r.totalMinor, r.currency)}
                  </strong>
                ),
              },
              {
                label: "Effective",
                render: (r) => formatCalendarDate(r.effectiveOn),
              },
              {
                label: "Assigned",
                render: (r) => <span className="tabular-nums">{r.assignmentCount ?? 0}</span>,
              },
              {
                label: "Status",
                render: (r) => <FeeBadge status={r.status} />,
              },
              {
                label: "Actions",
                render: (r) => (
                  <div className="flex flex-wrap gap-2">
                    <Link
                      to={`/fees/structures/${r.id}`}
                      className="btn-secondary px-2.5 py-1 text-xs"
                    >
                      <Eye size={14} />
                      View
                    </Link>
                    {r.status === "DRAFT" && (
                      <button
                        type="button"
                        className="btn-primary px-2.5 py-1 text-xs"
                        onClick={() => {
                          setActionError("");
                          setPublishTarget(r);
                        }}
                      >
                        <Send size={14} />
                        Publish
                      </button>
                    )}
                    {r.status === "PUBLISHED" && (
                      <button
                        type="button"
                        className="btn-primary px-2.5 py-1 text-xs"
                        onClick={() => setAssignTargetId(r.id)}
                      >
                        <UserPlus size={14} />
                        Assign
                      </button>
                    )}
                  </div>
                ),
              },
            ]}
          />
        )}
      </section>

      {showCreate && (
        <FeeStructureWizard
          classes={classes}
          categories={categories}
          onClose={() => setShowCreate(false)}
          onCreated={({ structure, published }) => {
            setShowCreate(false);
            setFeedback({
              success: published
                ? `Fee structure "${structure?.name}" created and published.`
                : `Fee structure "${structure?.name}" saved as draft.`,
            });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {assignTargetId && (
        <AssignFeesModal
          structures={structures}
          initialStructureId={assignTargetId}
          onClose={() => setAssignTargetId(null)}
          onAssigned={(res) => {
            setFeedback({
              success: `Assigned fees to ${res.assigned} student(s) (${res.alreadyAssigned} already assigned).`,
            });
            setRevision((v) => v + 1);
          }}
        />
      )}

      {publishTarget && (
        <FeeConfirmDialog
          title="Publish fee structure"
          description={`Publish "${publishTarget.name}" (${formatInrMinor(publishTarget.totalMinor)}) so it can be assigned to students?`}
          notice="Published fee structures become available for student fee assignment and cannot be reverted to draft."
          confirmLabel="Publish structure"
          busy={actionBusy}
          error={actionError}
          onConfirm={handlePublish}
          onClose={() => setPublishTarget(null)}
        />
      )}
    </div>
  );
}

import { useEffect, useMemo, useState } from "react";
import { Plus, Search, Tags } from "lucide-react";
import PageHeader from "../../../components/common/PageHeader";
import Modal from "../../../components/common/Modal";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatCalendarDate } from "../utils/feeFormatters";
import FeeBadge from "../components/FeeBadge";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";

export default function FeeCategoriesPage() {
  const [categories, setCategories] = useState([]);
  const [search, setSearch] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [showCreate, setShowCreate] = useState(false);
  const [name, setName] = useState("");
  const [code, setCode] = useState("");
  const [formError, setFormError] = useState("");
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .categories({ signal: controller.signal })
      .then((res) => setCategories(res.data || []))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [revision]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return categories;
    return categories.filter(
      (c) => c.name?.toLowerCase().includes(q) || c.code?.toLowerCase().includes(q)
    );
  }, [categories, search]);

  async function handleCreate(event) {
    event.preventDefault();
    setFormError("");
    const trimmedName = name.trim();
    const normalizedCode = code.trim().toUpperCase();
    if (!trimmedName) {
      setFormError("Enter a category name.");
      return;
    }
    if (!/^[A-Z0-9_-]{1,40}$/.test(normalizedCode)) {
      setFormError("Code must be 1–40 characters using letters, numbers, underscores, or hyphens.");
      return;
    }
    setBusy(true);
    try {
      await feeService.createCategory({ name: trimmedName, code: normalizedCode });
      setShowCreate(false);
      setName("");
      setCode("");
      setFeedback({ success: `Fee category "${trimmedName}" created.` });
      setRevision((v) => v + 1);
    } catch (err) {
      setFormError(feeErrorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-5">
      <PageHeader
        title="Fee categories"
        description="Standardize tuition, transport, lab, library, and examination line-item categories."
        action={
          <button
            type="button"
            className="btn-primary"
            onClick={() => {
              setFormError("");
              setShowCreate(true);
            }}
          >
            <Plus size={16} />
            New category
          </button>
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      <section className="card space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="relative w-full max-w-sm">
            <Search
              size={16}
              className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[var(--muted)]"
            />
            <input
              className="input pl-9"
              placeholder="Search category name or code…"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>
          <span className="text-xs text-[var(--muted)]">
            {filtered.length} of {categories.length} categories
          </span>
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading ? (
          <Loading />
        ) : (
          <SimpleTable
            rows={filtered}
            empty="No fee categories found. Create one to start building fee structures."
            columns={[
              {
                label: "Category name",
                render: (r) => (
                  <div className="flex items-center gap-2 font-semibold">
                    <Tags size={15} className="text-[var(--accent)]" />
                    <span>{r.name}</span>
                  </div>
                ),
              },
              {
                label: "Code",
                render: (r) => <code className="text-xs font-semibold">{r.code}</code>,
              },
              {
                label: "Structures using",
                render: (r) => <span className="tabular-nums">{r.usageCount ?? 0}</span>,
              },
              {
                label: "Status",
                render: (r) => <FeeBadge status={r.active ? "ACTIVE" : "INACTIVE"} />,
              },
              {
                label: "Created",
                render: (r) => formatCalendarDate(r.createdAt),
              },
            ]}
          />
        )}
      </section>

      {showCreate && (
        <Modal
          title="Create fee category"
          subtitle="Categories classify individual components inside fee structures."
          closeDisabled={busy}
          onClose={() => setShowCreate(false)}
        >
          <form className="space-y-4" onSubmit={handleCreate}>
            {formError && (
              <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
                {formError}
              </div>
            )}
            <label>
              <span className="label">Category name</span>
              <input
                className="input"
                maxLength={100}
                placeholder="e.g., Tuition Fee"
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
              />
            </label>
            <label>
              <span className="label">Category code</span>
              <input
                className="input uppercase"
                maxLength={40}
                pattern="[A-Za-z0-9_-]+"
                placeholder="e.g., TUITION"
                value={code}
                onChange={(e) => setCode(e.target.value.toUpperCase())}
                required
              />
              <span className="mt-1 block text-xs text-[var(--muted)]">
                Letters, numbers, underscores, or hyphens only.
              </span>
            </label>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                className="btn-secondary"
                disabled={busy}
                onClick={() => setShowCreate(false)}
              >
                Cancel
              </button>
              <button type="submit" className="btn-primary" disabled={busy}>
                {busy ? "Creating…" : "Create category"}
              </button>
            </div>
          </form>
        </Modal>
      )}
    </div>
  );
}

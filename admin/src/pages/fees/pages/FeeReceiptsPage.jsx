import { useEffect, useState } from "react";
import { Download, FileCheck2, Search } from "lucide-react";
import { Link } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  downloadBlob,
  enumLabel,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
} from "../utils/feeFormatters";
import FeeBadge from "../components/FeeBadge";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeePagination from "../components/FeePagination";

export default function FeeReceiptsPage() {
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({
    search: "",
    academicYear: "",
    classId: "",
    status: "",
    page: 1,
  });
  const [classes, setClasses] = useState([]);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);

  useEffect(() => {
    const t = setTimeout(() => {
      setFilters((f) => ({ ...f, search: searchInput.trim(), page: 1 }));
    }, 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  useEffect(() => {
    adminService.classes
      .list()
      .then((res) => setClasses(res?.data?.classes ?? res?.data ?? []))
      .catch(() => {});
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .receipts({ ...filters, limit: 20 }, { signal: controller.signal })
      .then((res) => setData(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters]);

  async function handleDownload(row) {
    try {
      const blob = await feeService.downloadReceipt(row.id);
      downloadBlob(blob, `${row.receiptNumber}.pdf`);
      setFeedback({ success: `Receipt ${row.receiptNumber}.pdf downloaded.` });
    } catch (err) {
      setFeedback({ error: feeErrorMessage(err) });
    }
  }

  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Fee receipts"
        description="Search issued payment receipts, inspect void status for reversed entries, and download PDF copies."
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
                placeholder="Receipt #, student, or reference…"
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
              onChange={(e) => setFilters((f) => ({ ...f, classId: e.target.value, page: 1 }))}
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
              onChange={(e) => setFilters((f) => ({ ...f, academicYear: e.target.value, page: 1 }))}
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
            <span className="label text-xs">Receipt status</span>
            <select
              className="input"
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value, page: 1 }))}
            >
              <option value="">All issued receipts</option>
              <option value="CONFIRMED">Valid (Confirmed)</option>
              <option value="REVERSED">Void (Reversed)</option>
            </select>
          </label>
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading && !data ? (
          <Loading />
        ) : (
          <>
            <SimpleTable
              rows={data?.receipts || []}
              empty="No fee receipts match your filter."
              columns={[
                {
                  label: "Receipt #",
                  render: (r) => (
                    <div className="flex items-center gap-2 font-semibold">
                      <FileCheck2 size={15} className="text-[var(--accent)]" />
                      <span>{r.receiptNumber}</span>
                    </div>
                  ),
                },
                {
                  label: "Student",
                  render: (r) => (
                    <div>
                      <Link
                        to={`/fees/accounts/${r.assignmentId}`}
                        className="font-semibold text-[var(--link)] hover:underline"
                      >
                        {r.studentName}
                      </Link>
                      <div className="text-xs text-[var(--muted)]">
                        {r.className} · {r.structureName}
                      </div>
                    </div>
                  ),
                },
                {
                  label: "Paid on",
                  render: (r) => formatCalendarDate(r.paidOn),
                },
                {
                  label: "Method",
                  render: (r) => enumLabel(r.method),
                },
                {
                  label: "Amount",
                  render: (r) => (
                    <strong className="tabular-nums">
                      {formatInrMinor(r.amountMinor, r.currency)}
                    </strong>
                  ),
                },
                {
                  label: "Status",
                  render: (r) => (
                    <FeeBadge
                      status={r.status}
                      label={r.status === "REVERSED" ? "Void (Reversed)" : "Issued"}
                    />
                  ),
                },
                {
                  label: "PDF",
                  render: (r) => (
                    <button
                      type="button"
                      className="btn-secondary px-2.5 py-1 text-xs"
                      onClick={() => handleDownload(r)}
                    >
                      <Download size={13} />
                      Download
                    </button>
                  ),
                },
              ]}
            />

            {data && (
              <FeePagination
                page={data.page}
                limit={data.limit}
                total={data.total}
                hasMore={data.hasMore}
                onPageChange={(page) => setFilters((f) => ({ ...f, page }))}
              />
            )}
          </>
        )}
      </section>
    </div>
  );
}

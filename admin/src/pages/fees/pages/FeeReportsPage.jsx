import { useEffect, useState } from "react";
import { Download, FileSpreadsheet, FileText, Info } from "lucide-react";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  PAYMENT_METHODS,
  addDaysIso,
  downloadBlob,
  feeErrorMessage,
  formatInrMinor,
  todayKolkata,
} from "../utils/feeFormatters";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";

export default function FeeReportsPage() {
  const today = todayKolkata();
  const [filters, setFilters] = useState({
    from: addDaysIso(today, -30),
    to: today,
    classId: "",
    academicYear: "",
    method: "",
    status: "",
  });
  const [classes, setClasses] = useState([]);
  const [summary, setSummary] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [exporting, setExporting] = useState("");
  const [feedback, setFeedback] = useState(null);

  useEffect(() => {
    adminService.classes
      .list()
      .then((res) => setClasses(res?.data?.classes ?? res?.data ?? []))
      .catch(() => {});
  }, []);

  useEffect(() => {
    if (!filters.from || !filters.to) return;
    if (filters.from > filters.to) {
      setError("Start date must be on or before end date.");
      setSummary(null);
      setLoading(false);
      return;
    }
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .reports(filters, { signal: controller.signal })
      .then((res) => setSummary(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters]);

  async function handleExport(format) {
    setExporting(format);
    setFeedback(null);
    try {
      const blob = await feeService.downloadReport({ ...filters, format });
      downloadBlob(blob, `blumark-fee-collections-${filters.from}-to-${filters.to}.${format}`);
      setFeedback({
        success: `Fee collections report exported as ${format.toUpperCase()}.`,
      });
    } catch (err) {
      setFeedback({ error: feeErrorMessage(err) });
    } finally {
      setExporting("");
    }
  }

  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Fee reports & exports"
        description="Preview confirmed and reversed collections across date ranges and export PDF or Excel ledgers."
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      <div className="fee-alert-info flex items-start gap-2.5 rounded-xl p-3.5 text-xs leading-relaxed">
        <Info size={16} className="mt-0.5 shrink-0" />
        <span>
          Collection totals reflect recorded payments whose payment date falls inside your selected
          date range (up to 366 days). Student account balances elsewhere in BluMark always reflect
          live current-state obligations.
        </span>
      </div>

      <section className="card space-y-4">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          <label>
            <span className="label text-xs">Start date</span>
            <input
              type="date"
              className="input"
              value={filters.from}
              onChange={(e) => setFilters((f) => ({ ...f, from: e.target.value }))}
              required
            />
          </label>
          <label>
            <span className="label text-xs">End date</span>
            <input
              type="date"
              className="input"
              value={filters.to}
              onChange={(e) => setFilters((f) => ({ ...f, to: e.target.value }))}
              required
            />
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
              <option value="">All academic years</option>
              {years.map((yr) => (
                <option key={yr} value={yr}>
                  {yr}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label text-xs">Payment method</span>
            <select
              className="input"
              value={filters.method}
              onChange={(e) => setFilters((f) => ({ ...f, method: e.target.value }))}
            >
              <option value="">All methods</option>
              {PAYMENT_METHODS.map((m) => (
                <option key={m.value} value={m.value}>
                  {m.label}
                </option>
              ))}
            </select>
          </label>
          <label>
            <span className="label text-xs">Payment status</span>
            <select
              className="input"
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value }))}
            >
              <option value="">All statuses</option>
              <option value="CONFIRMED">Confirmed</option>
              <option value="PENDING_CLEARANCE">Pending clearance</option>
              <option value="REVERSED">Reversed</option>
            </select>
          </label>
        </div>

        <div className="flex flex-wrap gap-2 border-t border-[var(--line)] pt-4">
          <button
            type="button"
            className="btn-primary"
            disabled={Boolean(exporting) || Boolean(error)}
            onClick={() => handleExport("xlsx")}
          >
            <FileSpreadsheet size={16} />
            {exporting === "xlsx" ? "Exporting Excel…" : "Export Excel (.xlsx)"}
          </button>
          <button
            type="button"
            className="btn-secondary"
            disabled={Boolean(exporting) || Boolean(error)}
            onClick={() => handleExport("pdf")}
          >
            <FileText size={16} />
            {exporting === "pdf" ? "Exporting PDF…" : "Export PDF (.pdf)"}
          </button>
        </div>
      </section>

      {error ? (
        <ErrorState message={error} />
      ) : loading && !summary ? (
        <Loading />
      ) : (
        summary && (
          <section className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Matching payments</span>
              <strong className="mt-1.5 block text-2xl tabular-nums">
                {summary.paymentCount ?? 0}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Entries inside range</p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Gross collected</span>
              <strong className="mt-1.5 block text-2xl tabular-nums text-emerald-600 dark:text-emerald-400">
                {formatInrMinor(summary.grossMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Confirmed + reversed entries</p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Reversed</span>
              <strong className="mt-1.5 block text-2xl tabular-nums text-rose-600 dark:text-rose-400">
                {formatInrMinor(summary.reversedMinor)}
              </strong>
              <p className="mt-1 text-xs text-[var(--muted)]">Excluded from net total</p>
            </div>
            <div className="fee-kpi-card">
              <span className="text-xs text-[var(--muted)]">Net collections</span>
              <strong className="mt-1.5 block text-2xl tabular-nums">
                {formatInrMinor(summary.netMinor)}
              </strong>
              <p className="mt-1 flex items-center gap-1 text-xs text-[var(--muted)]">
                <Download size={12} /> Ready to export above
              </p>
            </div>
          </section>
        )
      )}
    </div>
  );
}

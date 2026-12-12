import { useEffect, useState } from "react";
import { CheckCircle, Download, Eye, RotateCcw, Search } from "lucide-react";
import { Link, useSearchParams } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import {
  PAYMENT_METHODS,
  downloadBlob,
  enumLabel,
  feeErrorMessage,
  formatCalendarDate,
  formatInrMinor,
} from "../utils/feeFormatters";
import FeeBadge from "../components/FeeBadge";
import FeeConfirmDialog from "../components/FeeConfirmDialog";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeePagination from "../components/FeePagination";
import PaymentDetailsModal from "../components/PaymentDetailsModal";
import PaymentReversalDialog from "../components/PaymentReversalDialog";

export default function PaymentsPage() {
  const [searchParams] = useSearchParams();
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({
    search: "",
    from: "",
    to: "",
    method: "",
    status: searchParams.get("status") || "",
    classId: "",
    academicYear: "",
    page: 1,
  });
  const [classes, setClasses] = useState([]);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);

  const [selectedPayment, setSelectedPayment] = useState(null);
  const [confirmClearance, setConfirmClearance] = useState(null);
  const [reverseTarget, setReverseTarget] = useState(null);
  const [actionBusy, setActionBusy] = useState(false);
  const [actionError, setActionError] = useState("");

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
      .payments({ ...filters, limit: 20 }, { signal: controller.signal })
      .then((res) => setData(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters, revision]);

  async function handleDownloadReceipt(payment) {
    try {
      const blob = await feeService.downloadReceipt(payment.id);
      downloadBlob(blob, `${payment.receiptNumber}.pdf`);
      setFeedback({ success: `Receipt ${payment.receiptNumber}.pdf downloaded.` });
    } catch (err) {
      setFeedback({ error: feeErrorMessage(err) });
    }
  }

  async function handleConfirmClearance() {
    if (!confirmClearance) return;
    setActionBusy(true);
    setActionError("");
    try {
      await feeService.confirmPayment(confirmClearance.id);
      setConfirmClearance(null);
      setSelectedPayment(null);
      setFeedback({
        success: `Cheque payment for ${confirmClearance.studentName} confirmed.`,
      });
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
        title="Fee payments"
        description="Inspect recorded payments, confirm pending cheque clearances, download receipts, or reverse errors."
        action={
          <Link to="/fees/students" className="btn-primary">
            Record payment via account
          </Link>
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      <section className="card space-y-4">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-7">
          <label className="xl:col-span-2">
            <span className="label text-xs">Search</span>
            <div className="relative">
              <Search
                size={15}
                className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[var(--muted)]"
              />
              <input
                className="input pl-9"
                placeholder="Student, receipt #, or reference…"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
              />
            </div>
          </label>
          <label>
            <span className="label text-xs">From date</span>
            <input
              type="date"
              className="input"
              value={filters.from}
              onChange={(e) => setFilters((f) => ({ ...f, from: e.target.value, page: 1 }))}
            />
          </label>
          <label>
            <span className="label text-xs">To date</span>
            <input
              type="date"
              className="input"
              value={filters.to}
              onChange={(e) => setFilters((f) => ({ ...f, to: e.target.value, page: 1 }))}
            />
          </label>
          <label>
            <span className="label text-xs">Method</span>
            <select
              className="input"
              value={filters.method}
              onChange={(e) => setFilters((f) => ({ ...f, method: e.target.value, page: 1 }))}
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
            <span className="label text-xs">Status</span>
            <select
              className="input"
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value, page: 1 }))}
            >
              <option value="">All statuses</option>
              <option value="CONFIRMED">Confirmed</option>
              <option value="PENDING_CLEARANCE">Pending clearance</option>
              <option value="REVERSED">Reversed</option>
            </select>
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
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3">
          <label className="w-full max-w-xs">
            <span className="label text-xs">Academic year</span>
            <select
              className="input"
              value={filters.academicYear}
              onChange={(e) => setFilters((f) => ({ ...f, academicYear: e.target.value, page: 1 }))}
            >
              <option value="">All academic years</option>
              {years.map((yr) => (
                <option key={yr} value={yr}>
                  {yr}
                </option>
              ))}
            </select>
          </label>
          {(filters.from ||
            filters.to ||
            filters.method ||
            filters.status ||
            filters.classId ||
            filters.academicYear ||
            filters.search) && (
            <button
              type="button"
              className="btn-secondary self-end text-xs"
              onClick={() => {
                setSearchInput("");
                setFilters({
                  search: "",
                  from: "",
                  to: "",
                  method: "",
                  status: "",
                  classId: "",
                  academicYear: "",
                  page: 1,
                });
              }}
            >
              Reset filters
            </button>
          )}
        </div>

        {error ? (
          <ErrorState message={error} />
        ) : loading && !data ? (
          <Loading />
        ) : (
          <>
            <SimpleTable
              rows={data?.payments || []}
              empty="No payments match your filter criteria."
              columns={[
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
                  label: "Method & ref",
                  render: (r) => (
                    <div>
                      <div className="font-medium">{enumLabel(r.method)}</div>
                      {r.reference && (
                        <div className="text-xs text-[var(--muted)]">{r.reference}</div>
                      )}
                    </div>
                  ),
                },
                {
                  label: "Receipt",
                  render: (r) => (
                    <span className="text-xs font-medium">{r.receiptNumber || "Pending"}</span>
                  ),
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
                  render: (r) => <FeeBadge status={r.status} />,
                },
                {
                  label: "Actions",
                  render: (r) => (
                    <div className="flex flex-wrap gap-1.5">
                      <button
                        type="button"
                        className="btn-secondary px-2 py-1 text-xs"
                        onClick={() => setSelectedPayment(r)}
                      >
                        <Eye size={13} />
                        Details
                      </button>
                      {r.receiptNumber && (
                        <button
                          type="button"
                          className="btn-secondary px-2 py-1 text-xs"
                          onClick={() => handleDownloadReceipt(r)}
                        >
                          <Download size={13} />
                          Receipt
                        </button>
                      )}
                      {r.status === "PENDING_CLEARANCE" && (
                        <button
                          type="button"
                          className="btn-primary px-2 py-1 text-xs"
                          onClick={() => {
                            setActionError("");
                            setConfirmClearance(r);
                          }}
                        >
                          <CheckCircle size={13} />
                          Confirm
                        </button>
                      )}
                      {r.status !== "REVERSED" && (
                        <button
                          type="button"
                          className="btn-secondary px-2 py-1 text-xs text-rose-600"
                          onClick={() => setReverseTarget(r)}
                        >
                          <RotateCcw size={13} />
                          Reverse
                        </button>
                      )}
                    </div>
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

      {selectedPayment && (
        <PaymentDetailsModal
          payment={selectedPayment}
          busy={actionBusy}
          onDownloadReceipt={handleDownloadReceipt}
          onConfirmClearance={(p) => {
            setActionError("");
            setConfirmClearance(p);
          }}
          onRequestReverse={(p) => {
            setSelectedPayment(null);
            setReverseTarget(p);
          }}
          onClose={() => setSelectedPayment(null)}
        />
      )}

      {confirmClearance && (
        <FeeConfirmDialog
          title="Confirm cheque clearance"
          description={`Confirm cheque clearance for ${formatInrMinor(confirmClearance.amountMinor, confirmClearance.currency)} from ${confirmClearance.studentName}?`}
          notice="Confirming updates the student's ledger balance, generates an official receipt, and sends a notification."
          confirmLabel="Confirm clearance"
          busy={actionBusy}
          error={actionError}
          onConfirm={handleConfirmClearance}
          onClose={() => setConfirmClearance(null)}
        />
      )}

      {reverseTarget && (
        <PaymentReversalDialog
          payment={reverseTarget}
          onClose={() => setReverseTarget(null)}
          onReversed={() => {
            setReverseTarget(null);
            setFeedback({ success: "Payment reversed successfully." });
            setRevision((v) => v + 1);
          }}
        />
      )}
    </div>
  );
}

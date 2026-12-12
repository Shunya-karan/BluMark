import { useEffect, useState } from "react";
import { ArrowUpRight, Search, UserPlus } from "lucide-react";
import { Link } from "react-router-dom";
import PageHeader from "../../../components/common/PageHeader";
import { ErrorState, Loading } from "../../../components/common/DataState";
import SimpleTable from "../../../components/tables/SimpleTable";
import { adminService } from "../../../services/adminService";
import { feeService } from "../../../services/feeService";
import { feeErrorMessage, formatCalendarDate, formatInrMinor } from "../utils/feeFormatters";
import AssignFeesModal from "../components/AssignFeesModal";
import FeeBadge from "../components/FeeBadge";
import FeeFeedbackBanner from "../components/FeeFeedbackBanner";
import FeePagination from "../components/FeePagination";

export default function StudentFeesPage() {
  const [searchInput, setSearchInput] = useState("");
  const [filters, setFilters] = useState({
    search: "",
    classId: "",
    academicYear: "",
    status: "",
    overdueOnly: false,
    sort: "name_asc",
    page: 1,
  });
  const [classes, setClasses] = useState([]);
  const [structures, setStructures] = useState([]);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [feedback, setFeedback] = useState(null);
  const [revision, setRevision] = useState(0);
  const [showAssign, setShowAssign] = useState(false);

  useEffect(() => {
    const t = setTimeout(() => {
      setFilters((f) => ({ ...f, search: searchInput.trim(), page: 1 }));
    }, 250);
    return () => clearTimeout(t);
  }, [searchInput]);

  useEffect(() => {
    Promise.all([adminService.classes.list(), feeService.structures({ status: "PUBLISHED" })])
      .then(([clsRes, strRes]) => {
        setClasses(clsRes?.data?.classes ?? clsRes?.data ?? []);
        setStructures(strRes?.data ?? []);
      })
      .catch(() => {});
  }, [revision]);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setError("");
    feeService
      .students(
        {
          search: filters.search,
          classId: filters.classId,
          academicYear: filters.academicYear,
          status: filters.status,
          overdueOnly: filters.overdueOnly ? "true" : undefined,
          sort: filters.sort,
          page: filters.page,
          limit: 20,
        },
        { signal: controller.signal }
      )
      .then((res) => setData(res.data))
      .catch((err) => {
        if (err.name === "CanceledError") return;
        setError(feeErrorMessage(err));
      })
      .finally(() => setLoading(false));
    return () => controller.abort();
  }, [filters, revision]);

  const years = [...new Set(classes.map((c) => c.academicYear).filter(Boolean))];

  return (
    <div className="space-y-5">
      <PageHeader
        title="Student fee accounts"
        description="Search enrolled students, inspect balances, record manual payments, and manage adjustments."
        action={
          <button type="button" className="btn-primary" onClick={() => setShowAssign(true)}>
            <UserPlus size={16} />
            Assign fees
          </button>
        }
      />

      <FeeFeedbackBanner feedback={feedback} onDismiss={() => setFeedback(null)} />

      <section className="card space-y-4">
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
          <label>
            <span className="label text-xs">Search student</span>
            <div className="relative">
              <Search
                size={15}
                className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[var(--muted)]"
              />
              <input
                className="input pl-9"
                placeholder="Name, ID, or email…"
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
            <span className="label text-xs">Account status</span>
            <select
              className="input"
              value={filters.status}
              onChange={(e) => setFilters((f) => ({ ...f, status: e.target.value, page: 1 }))}
            >
              <option value="">All statuses</option>
              <option value="UNASSIGNED">Unassigned</option>
              <option value="UNPAID">Unpaid</option>
              <option value="PARTIALLY_PAID">Partially paid</option>
              <option value="PAID">Paid</option>
            </select>
          </label>
          <label>
            <span className="label text-xs">Sort by</span>
            <select
              className="input"
              value={filters.sort}
              onChange={(e) => setFilters((f) => ({ ...f, sort: e.target.value, page: 1 }))}
            >
              <option value="name_asc">Name (A–Z)</option>
              <option value="name_desc">Name (Z–A)</option>
              <option value="outstanding_desc">Highest outstanding</option>
              <option value="due_asc">Earliest due date</option>
            </select>
          </label>
        </div>

        <label className="inline-flex items-center gap-2 text-sm">
          <input
            type="checkbox"
            checked={filters.overdueOnly}
            onChange={(e) => setFilters((f) => ({ ...f, overdueOnly: e.target.checked, page: 1 }))}
          />
          <span>Show accounts with overdue balances only</span>
        </label>

        {error ? (
          <ErrorState message={error} />
        ) : loading && !data ? (
          <Loading />
        ) : (
          <>
            <SimpleTable
              rows={data?.students || []}
              rowKey="studentId"
              empty="No student fee accounts match the selected filters."
              columns={[
                {
                  label: "Student",
                  render: (r) => (
                    <div>
                      <Link
                        to={`/fees/students/${r.studentId}`}
                        className="font-semibold text-[var(--link)] hover:underline"
                      >
                        {r.fullName}
                      </Link>
                      <div className="text-xs text-[var(--muted)]">
                        {r.studentNumber ? `#${r.studentNumber} · ` : ""}
                        {r.className} ({r.academicYear})
                      </div>
                    </div>
                  ),
                },
                {
                  label: "Assignments",
                  render: (r) => <span className="tabular-nums">{r.assignmentCount ?? 0}</span>,
                },
                {
                  label: "Net payable",
                  render: (r) => (
                    <span className="tabular-nums">{formatInrMinor(r.payableMinor)}</span>
                  ),
                },
                {
                  label: "Paid",
                  render: (r) => (
                    <span className="tabular-nums text-emerald-600 dark:text-emerald-400">
                      {formatInrMinor(r.paidMinor)}
                    </span>
                  ),
                },
                {
                  label: "Outstanding",
                  render: (r) => (
                    <div>
                      <strong className="tabular-nums">{formatInrMinor(r.outstandingMinor)}</strong>
                      {r.overdueMinor > 0 && (
                        <div className="text-xs text-rose-600 dark:text-rose-400">
                          Overdue {formatInrMinor(r.overdueMinor)}
                        </div>
                      )}
                    </div>
                  ),
                },
                {
                  label: "Next due",
                  render: (r) => formatCalendarDate(r.nextDueOn),
                },
                {
                  label: "Status",
                  render: (r) => <FeeBadge status={r.status} />,
                },
                {
                  label: "Action",
                  render: (r) => (
                    <Link
                      to={`/fees/students/${r.studentId}`}
                      className="btn-secondary px-2.5 py-1 text-xs"
                    >
                      Open account
                      <ArrowUpRight size={13} />
                    </Link>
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

      {showAssign && (
        <AssignFeesModal
          structures={structures}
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

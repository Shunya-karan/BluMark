import { useEffect, useRef, useState } from "react";
import { ReceiptText } from "lucide-react";
import api from "../../services/api";
import { adminService } from "../../services/adminService";
import { studentService } from "../../services/studentService";

const path = "/admin/fees";
const money = (minor) =>
  new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
  }).format(minor / 100);
const today = () =>
  new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(new Date());
const date = (value) => value?.slice(0, 10) || "";
const label = (value) => value.toLowerCase().replaceAll("_", " ");
const rows = (response, key) =>
  Array.isArray(response?.data)
    ? response.data
    : (response?.data?.[key] ?? response?.data?.items ?? []);
function downloadFile(blob, name) {
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

const field = "input w-full";
const box = "card space-y-3 rounded-2xl border p-4 sm:p-5";
const primary = "btn-primary rounded-lg px-4 py-2 disabled:opacity-50";

function minor(raw) {
  if (!/^\d{1,8}(\.\d{1,2})?$/.test(raw))
    throw new Error("Enter an amount in rupees with at most two decimal places.");
  const [whole, decimal = ""] = raw.split(".");
  const amount = Number(whole) * 100 + Number(decimal.padEnd(2, "0"));
  if (amount < 1 || amount > 2147483647)
    throw new Error("Enter a positive amount within the permitted range.");
  return amount;
}

function Field({ label: title, children }) {
  return (
    <label className="grid gap-1 text-sm font-medium">
      {title}
      {children}
    </label>
  );
}

function Setup({ classes, categories, structures, submit, busy }) {
  const [components, setComponents] = useState(() => [crypto.randomUUID()]);
  const [schedule, setSchedule] = useState(() => [crypto.randomUUID()]);
  const add = (set) => set((current) => [...current, crypto.randomUUID()]);
  const drop = (set, id) => set((current) => current.filter((item) => item !== id));

  return (
    <div className="grid gap-4 xl:grid-cols-[minmax(0,2fr)_minmax(0,3fr)]">
      <section className={box}>
        <h2 className="text-lg font-semibold">Fee categories</h2>
        <form
          className="grid gap-3"
          onSubmit={(event) =>
            submit(event, (data) =>
              api.post(path + "/categories", { name: data.get("name"), code: data.get("code") })
            )
          }
        >
          <Field label="Name">
            <input name="name" className={field} required maxLength={100} />
          </Field>
          <Field label="Code">
            <input
              name="code"
              className={field}
              required
              maxLength={40}
              pattern="[A-Za-z0-9_\\-]+"
            />
          </Field>
          <div>
            <button className={primary} disabled={busy}>
              Add category
            </button>
          </div>
        </form>
        <ul className="divide-y text-sm">
          {categories.map((category) => (
            <li key={category.id} className="flex justify-between gap-3 py-2">
              <span>{category.name}</span>
              <span>{category.code}</span>
            </li>
          ))}
        </ul>
      </section>

      <section className={box}>
        <h2 className="text-lg font-semibold">Fee structures</h2>
        <form
          className="grid gap-3"
          onSubmit={(event) =>
            submit(event, (data) =>
              api.post(path + "/structures", {
                name: data.get("name"),
                classId: data.get("classId"),
                effectiveOn: data.get("effectiveOn"),
                items: components.map((id) => ({
                  categoryId: data.get("category-" + id),
                  label: data.get("component-" + id),
                  amountMinor: minor(data.get("amount-" + id)),
                  mandatory: data.has("mandatory-" + id),
                })),
                schedule: schedule.map((id) => ({
                  label: data.get("installment-" + id),
                  dueOn: data.get("date-" + id),
                  amountMinor: minor(data.get("due-" + id)),
                })),
              })
            )
          }
        >
          <Field label="Structure name">
            <input name="name" className={field} required maxLength={120} />
          </Field>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Class">
              <select name="classId" className={field} required>
                <option value="">Select a class</option>
                {classes.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.name} {item.division} · {item.academicYear}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Effective date">
              <input
                name="effectiveOn"
                type="date"
                className={field}
                defaultValue={today()}
                required
              />
            </Field>
          </div>
          <fieldset className="grid gap-2 rounded-xl border p-3">
            <legend className="px-1 text-sm font-semibold">Components</legend>
            {components.map((id) => (
              <div className="grid gap-2 sm:grid-cols-2" key={id}>
                <Field label="Category">
                  <select className={field} name={"category-" + id} required>
                    <option value="">Select a category</option>
                    {categories
                      .filter((item) => item.active)
                      .map((item) => (
                        <option key={item.id} value={item.id}>
                          {item.name}
                        </option>
                      ))}
                  </select>
                </Field>
                <Field label="Description">
                  <input className={field} name={"component-" + id} maxLength={160} required />
                </Field>
                <Field label="Amount (₹)">
                  <input className={field} name={"amount-" + id} inputMode="decimal" required />
                </Field>
                <div className="flex flex-wrap items-end gap-3">
                  <label className="text-sm">
                    <input type="checkbox" name={"mandatory-" + id} defaultChecked /> Mandatory
                  </label>
                  {components.length > 1 && (
                    <button
                      className="text-sm underline"
                      type="button"
                      onClick={() => drop(setComponents, id)}
                    >
                      Remove component
                    </button>
                  )}
                </div>
              </div>
            ))}
            <button
              type="button"
              className="justify-self-start text-sm underline"
              disabled={components.length >= 25}
              onClick={() => add(setComponents)}
            >
              Add another component
            </button>
          </fieldset>
          <fieldset className="grid gap-2 rounded-xl border p-3">
            <legend className="px-1 text-sm font-semibold">Installment schedule</legend>
            {schedule.map((id) => (
              <div className="grid gap-2 sm:grid-cols-3" key={id}>
                <Field label="Installment name">
                  <input className={field} name={"installment-" + id} maxLength={120} required />
                </Field>
                <Field label="Due date">
                  <input className={field} name={"date-" + id} type="date" required />
                </Field>
                <Field label="Amount (₹)">
                  <input className={field} name={"due-" + id} inputMode="decimal" required />
                </Field>
                {schedule.length > 1 && (
                  <button
                    className="justify-self-start text-sm underline"
                    type="button"
                    onClick={() => drop(setSchedule, id)}
                  >
                    Remove installment
                  </button>
                )}
              </div>
            ))}
            <button
              type="button"
              className="justify-self-start text-sm underline"
              disabled={schedule.length >= 24}
              onClick={() => add(setSchedule)}
            >
              Add another installment
            </button>
          </fieldset>
          <div>
            <button className={primary} disabled={busy || categories.length === 0}>
              Save draft
            </button>
          </div>
        </form>
        <ul className="divide-y text-sm">
          {structures.map((item) => (
            <li className="flex flex-wrap items-center justify-between gap-2 py-3" key={item.id}>
              <div>
                <strong>{item.name}</strong>
                <p>
                  {item.academicYear} · {label(item.status)} ·{" "}
                  {money(item.items.reduce((sum, row) => sum + row.amountMinor, 0))}
                </p>
              </div>
              {item.status === "DRAFT" && (
                <button
                  className={primary}
                  disabled={busy}
                  onClick={() => {
                    if (window.confirm("Publish this fee structure?"))
                      submit(null, () =>
                        api.post(path + "/structures/" + item.id + "/publish", {})
                      );
                  }}
                >
                  Publish
                </button>
              )}
            </li>
          ))}
        </ul>
      </section>
    </div>
  );
}

function Accounts({ structures, submit, busy, revision }) {
  const [structureId, setStructureId] = useState("");
  const [filter, setFilter] = useState("");
  const [students, setStudents] = useState([]);
  const [studentId, setStudent] = useState("");
  const [assignmentId, setAssignment] = useState("");
  const [details, setDetails] = useState(null);
  const [assignments, setAssignments] = useState([]);
  const [page, setPage] = useState(1);
  const [hasMore, setHasMore] = useState(false);
  const [loadError, setLoadError] = useState("");
  const key = useRef(null);
  const selectedStructure = structures.find((item) => item.id === structureId);

  useEffect(() => {
    let alive = true;
    setStudents([]);
    setStudent("");
    studentService
      .list({ search: filter || undefined, classId: selectedStructure?.classId })
      .then((response) => {
        if (alive) setStudents(rows(response, "students"));
      })
      .catch(() => {
        if (alive) setLoadError("Students could not be loaded.");
      });
    return () => {
      alive = false;
    };
  }, [filter, selectedStructure?.classId]);

  useEffect(() => {
    let alive = true;
    api
      .get(path + "/assignments", { params: { page, studentId: studentId || undefined } })
      .then(({ data }) => {
        if (alive) {
          setAssignments(data.assignments);
          setHasMore(data.hasMore);
        }
      })
      .catch(() => {
        if (alive) setLoadError("Fee assignments could not be loaded.");
      });
    return () => {
      alive = false;
    };
  }, [page, studentId, revision]);

  useEffect(() => {
    let alive = true;
    setDetails(null);
    if (assignmentId)
      api
        .get(path + "/assignments/" + assignmentId)
        .then(({ data }) => {
          if (alive) setDetails(data);
        })
        .catch(() => {
          if (alive) setLoadError("The selected fee assignment could not be loaded.");
        });
    return () => {
      alive = false;
    };
  }, [assignmentId, revision]);

  return (
    <div className="grid gap-4">
      {loadError && <p role="alert">{loadError}</p>}
      <section className={box}>
        <h2 className="text-lg font-semibold">Find students and assign fees</h2>
        <form
          className="grid gap-3 sm:grid-cols-2"
          onSubmit={(event) => {
            event.preventDefault();
            const ids = new FormData(event.currentTarget).getAll("students");
            if (!ids.length || !selectedStructure) return;
            submit(null, async () => {
              const payload = { structureId, studentIds: ids };
              const { data } = await api.post(path + "/assignments/preview", payload);
              if (data.eligible === 0)
                return { data: { assigned: 0, alreadyAssigned: data.alreadyAssigned } };
              if (
                !window.confirm(
                  "Assign " +
                    money(data.totalMinor) +
                    " across " +
                    data.eligible +
                    " student(s)? " +
                    data.alreadyAssigned +
                    " existing assignment(s) will be skipped."
                )
              )
                return null;
              return api.post(path + "/assignments", payload);
            });
          }}
        >
          <Field label="Published structure">
            <select
              className={field}
              value={structureId}
              required
              onChange={(event) => setStructureId(event.target.value)}
            >
              <option value="">Select a structure</option>
              {structures
                .filter((item) => item.status === "PUBLISHED")
                .map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.name}
                  </option>
                ))}
            </select>
          </Field>
          <Field label="Search students">
            <input
              className={field}
              value={filter}
              onChange={(event) => setFilter(event.target.value)}
              placeholder="Name or student number"
            />
          </Field>
          <Field label="Select students to assign">
            <select className={field} multiple name="students" size={5} required>
              {students.map((item) => (
                <option key={item.id} value={item.id}>
                  {item.fullName} · {item.studentNumber ?? item.studentDetails?.studentNumber}
                </option>
              ))}
            </select>
          </Field>
          <div className="self-end">
            <button className={primary} disabled={busy || !structureId}>
              Review assignment
            </button>
          </div>
        </form>
      </section>
      <section className={box}>
        <h2 className="text-lg font-semibold">Student fee accounts</h2>
        <Field label="Filter accounts by student">
          <select
            className={field}
            value={studentId}
            onChange={(event) => {
              setStudent(event.target.value);
              setPage(1);
              setAssignment("");
            }}
          >
            <option value="">All assigned students</option>
            {students.map((item) => (
              <option key={item.id} value={item.id}>
                {item.fullName}
              </option>
            ))}
          </select>
        </Field>
        {assignments.length === 0 && (
          <p className="text-sm">No fee assignments for this selection.</p>
        )}
        <ul className="divide-y">
          {assignments.map((row) => (
            <li key={row.id} className="flex flex-wrap items-center justify-between gap-2 py-2">
              <div>
                <strong>{row.studentName}</strong>
                <p>
                  {row.snapshot.name} · {row.academicYear}
                </p>
              </div>
              <button
                type="button"
                className="rounded-lg border px-3 py-2 text-sm"
                onClick={() => setAssignment(row.id)}
              >
                View account
              </button>
            </li>
          ))}
        </ul>
        <div className="flex gap-3">
          {page > 1 && (
            <button type="button" className="underline" onClick={() => setPage(page - 1)}>
              Previous
            </button>
          )}
          {hasMore && (
            <button type="button" className="underline" onClick={() => setPage(page + 1)}>
              Next
            </button>
          )}
        </div>
      </section>
      {details && (
        <section className={box} key={details.id}>
          <h2 className="text-lg font-semibold">{details.snapshot.name}</h2>
          <dl className="flex flex-wrap gap-x-6 gap-y-3">
            {Object.entries({
              Payable: details.payableMinor,
              Collected: details.paidMinor,
              Outstanding: details.outstandingMinor,
              Overdue: details.overdueMinor,
            }).map(([name, amount]) => (
              <div key={name}>
                <dt className="text-sm">{name}</dt>
                <dd className="text-xl font-bold">{money(amount)}</dd>
              </div>
            ))}
          </dl>
          {details.outstandingMinor > 0 && (
            <button
              className="rounded-lg border px-3 py-2 text-sm"
              disabled={busy}
              onClick={() => {
                if (window.confirm("Send an in-app reminder to this student?")) {
                  submit(
                    null,
                    () => api.post(path + "/assignments/" + details.id + "/reminder", {}),
                    { refresh: false, success: "Reminder sent." }
                  );
                }
              }}
            >
              Send fee reminder
            </button>
          )}
          <h3 className="font-semibold">Record a payment received outside BluMark</h3>
          <form
            className="grid gap-3 sm:grid-cols-2"
            onChange={() => {
              key.current = null;
            }}
            onSubmit={(event) => {
              event.preventDefault();
              const formData = new FormData(event.currentTarget);
              if (!window.confirm("Record this payment and its installment allocations?")) return;
              submit(null, async () => {
                const allocations = details.installments.flatMap((item) => {
                  const value = formData.get(item.id);
                  return value ? [{ installmentId: item.id, amountMinor: minor(value) }] : [];
                });
                if (!allocations.length)
                  throw new Error("Enter at least one installment allocation.");
                key.current ??= crypto.randomUUID();
                const response = await api.post(path + "/payments", {
                  assignmentId: details.id,
                  idempotencyKey: key.current,
                  amountMinor: allocations.reduce((sum, row) => sum + row.amountMinor, 0),
                  allocations,
                  method: formData.get("method"),
                  paidOn: formData.get("paidOn"),
                  reference: formData.get("reference") || undefined,
                  remarks: formData.get("remarks") || undefined,
                });
                key.current = null;
                return response;
              });
            }}
          >
            {details.installments
              .filter((item) => item.outstandingMinor > 0)
              .map((item) => (
                <Field
                  key={item.id}
                  label={item.label + " · " + money(item.outstandingMinor) + " outstanding"}
                >
                  <input
                    name={item.id}
                    className={field}
                    inputMode="decimal"
                    placeholder="Amount to allocate (₹)"
                  />
                </Field>
              ))}
            <Field label="Payment method">
              <select className={field} name="method">
                {["CASH", "UPI", "BANK_TRANSFER", "CHEQUE", "DEMAND_DRAFT", "OTHER"].map((item) => (
                  <option key={item} value={item}>
                    {label(item)}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Payment date">
              <input
                className={field}
                name="paidOn"
                type="date"
                defaultValue={today()}
                max={today()}
                required
              />
            </Field>
            <Field label="Transaction reference">
              <input className={field} name="reference" maxLength={100} />
            </Field>
            <Field label="Remarks">
              <input className={field} name="remarks" maxLength={500} />
            </Field>
            <div>
              <button className={primary} disabled={busy || details.outstandingMinor <= 0}>
                Review payment
              </button>
            </div>
          </form>
          <h3 className="font-semibold">Payment history</h3>
          <ul className="divide-y text-sm">
            {details.payments.map((payment) => (
              <li
                className="flex flex-wrap items-center justify-between gap-3 py-2"
                key={payment.id}
              >
                <span>
                  {money(payment.amountMinor)} · {date(payment.paidOn)} · {label(payment.status)}
                  {payment.receiptNumber ? " · " + payment.receiptNumber : ""}
                </span>
                <div className="flex gap-3">
                  {payment.receiptNumber && (
                    <button
                      className="underline"
                      disabled={busy}
                      onClick={() =>
                        submit(
                          null,
                          async () => {
                            const blob = await api.get(
                              path + "/receipts/" + payment.id + "/download",
                              { responseType: "blob" }
                            );
                            downloadFile(blob, payment.receiptNumber + ".pdf");
                            return null;
                          },
                          { refresh: false, success: "Receipt downloaded." }
                        )
                      }
                    >
                      Download receipt
                    </button>
                  )}
                  {payment.status === "PENDING_CLEARANCE" && (
                    <button
                      className="underline"
                      disabled={busy}
                      onClick={() => {
                        if (window.confirm("Confirm this cheque has cleared?"))
                          submit(null, () =>
                            api.post(path + "/payments/" + payment.id + "/confirm", {})
                          );
                      }}
                    >
                      Confirm clearance
                    </button>
                  )}
                  {payment.status !== "REVERSED" && (
                    <button
                      className="underline"
                      disabled={busy}
                      onClick={() => {
                        const reason = window.prompt(
                          "Enter the reason for reversing this payment."
                        );
                        if (reason?.trim().length >= 5)
                          submit(null, () =>
                            api.post(path + "/payments/" + payment.id + "/reverse", { reason })
                          );
                      }}
                    >
                      Reverse payment
                    </button>
                  )}
                </div>
              </li>
            ))}
          </ul>
          <form
            className="grid gap-3 sm:grid-cols-2"
            onSubmit={(event) => {
              event.preventDefault();
              if (window.confirm("Apply this fee adjustment?"))
                submit(event, (data) =>
                  api.post(path + "/adjustments", {
                    assignmentId: details.id,
                    installmentId: data.get("installment"),
                    kind: data.get("kind"),
                    amountMinor: minor(data.get("amount")),
                    reason: data.get("reason"),
                  })
                );
            }}
          >
            <h3 className="font-semibold sm:col-span-2">Apply an adjustment</h3>
            <Field label="Installment">
              <select name="installment" className={field} required>
                {details.installments.map((item) => (
                  <option key={item.id} value={item.id}>
                    {item.label}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Adjustment type">
              <select name="kind" className={field}>
                {["SCHOLARSHIP", "DISCOUNT", "CONCESSION", "WAIVER", "CHARGE"].map((item) => (
                  <option key={item} value={item}>
                    {label(item)}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Amount (₹)">
              <input name="amount" className={field} inputMode="decimal" required />
            </Field>
            <Field label="Reason">
              <input name="reason" className={field} minLength={5} maxLength={500} required />
            </Field>
            <div>
              <button className={primary} disabled={busy}>
                Review adjustment
              </button>
            </div>
          </form>
        </section>
      )}
    </div>
  );
}

function Reports({ classes, totals, filters, setFilters, submit, busy }) {
  return (
    <section className={box}>
      <h2 className="text-lg font-semibold">Collections and balances</h2>
      <div className="grid gap-3 sm:grid-cols-2">
        <Field label="Academic year">
          <input
            className={field}
            value={filters.academicYear}
            onChange={(event) => setFilters({ ...filters, academicYear: event.target.value })}
            placeholder="All academic years"
          />
        </Field>
        <Field label="Class">
          <select
            className={field}
            value={filters.classId}
            onChange={(event) => setFilters({ ...filters, classId: event.target.value })}
          >
            <option value="">All classes</option>
            {classes.map((item) => (
              <option key={item.id} value={item.id}>
                {item.name} {item.division}
              </option>
            ))}
          </select>
        </Field>
      </div>
      {totals && (
        <dl className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          {Object.entries({
            Assigned: totals.assignedMinor,
            Collected: totals.paidMinor,
            Outstanding: totals.outstandingMinor,
            Overdue: totals.overdueMinor,
          }).map(([name, value]) => (
            <div key={name} className="rounded-xl border p-3">
              <dt className="text-sm">{name}</dt>
              <dd className="text-xl font-semibold">{money(value)}</dd>
            </div>
          ))}
        </dl>
      )}
      {totals && (
        <p className="text-sm">
          {totals.paidStudents} paid · {totals.partialStudents} partially paid ·{" "}
          {totals.unpaidStudents} unpaid
        </p>
      )}
      <form
        className="grid gap-3 sm:grid-cols-2"
        onSubmit={(event) =>
          submit(
            event,
            async (fields) => {
              const params = Object.fromEntries([...fields].filter(([, value]) => value));
              if (filters.classId) params.classId = filters.classId;
              if (filters.academicYear.trim()) params.academicYear = filters.academicYear.trim();
              const blob = await api.get(path + "/reports/download", {
                params,
                responseType: "blob",
              });
              downloadFile(blob, "blumark-fee-collections." + params.format);
              return null;
            },
            { refresh: false, success: "Collections report downloaded." }
          )
        }
      >
        <h3 className="font-semibold sm:col-span-2">Export a collections report</h3>
        <Field label="Start date">
          <input type="date" name="from" required className={field} />
        </Field>
        <Field label="End date">
          <input type="date" name="to" required className={field} defaultValue={today()} />
        </Field>
        <Field label="Payment method">
          <select className={field} name="method">
            <option value="">All methods</option>
            {["CASH", "UPI", "BANK_TRANSFER", "CHEQUE", "DEMAND_DRAFT", "OTHER"].map((item) => (
              <option key={item} value={item}>
                {label(item)}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Payment status">
          <select className={field} name="status">
            <option value="">All statuses</option>
            {["PENDING_CLEARANCE", "CONFIRMED", "REVERSED"].map((item) => (
              <option key={item} value={item}>
                {label(item)}
              </option>
            ))}
          </select>
        </Field>
        <Field label="File format">
          <select className={field} name="format">
            <option value="xlsx">Excel</option>
            <option value="pdf">PDF</option>
          </select>
        </Field>
        <div className="self-end">
          <button className={primary} disabled={busy}>
            Download report
          </button>
        </div>
      </form>
    </section>
  );
}

export default function FeesPage() {
  const [tab, setTab] = useState("overview");
  const [filters, setFilters] = useState({ classId: "", academicYear: "" });
  const [totals, setTotals] = useState(null);
  const [data, setData] = useState({ classes: [], categories: [], structures: [] });
  const [revision, setRevision] = useState(0);
  const [busy, setBusy] = useState(false);
  const submitting = useRef(false);
  const [feedback, setFeedback] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let alive = true;
    Promise.all([
      adminService.classes.list(),
      api.get(path + "/categories"),
      api.get(path + "/structures"),
    ])
      .then(([classes, categories, structures]) => {
        if (alive)
          setData({
            classes: rows(classes, "classes"),
            categories: rows(categories),
            structures: rows(structures),
          });
      })
      .catch(() => {
        if (alive) setFeedback({ error: "Fee management could not be loaded." });
      })
      .finally(() => {
        if (alive) setLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [revision]);

  useEffect(() => {
    if (tab !== "overview") return;
    let alive = true;
    setTotals(null);
    api
      .get(path + "/dashboard", {
        params: {
          classId: filters.classId || undefined,
          academicYear: filters.academicYear.trim() || undefined,
        },
      })
      .then(({ data: metrics }) => {
        if (alive) setTotals(metrics);
      })
      .catch(() => {
        if (alive) setFeedback({ error: "The fees overview could not be loaded." });
      });
    return () => {
      alive = false;
    };
  }, [tab, revision, filters]);

  async function submit(event, action, options = {}) {
    event?.preventDefault();
    if (submitting.current) return;
    const form = event?.currentTarget;
    const payload = form ? new FormData(form) : null;
    submitting.current = true;
    setBusy(true);
    setFeedback(null);
    try {
      const response = await action(payload);
      if (response === null && !options.success) return;
      form?.reset();
      setFeedback({
        success:
          response?.data?.assigned == null
            ? (options.success ?? "Changes saved.")
            : response.data.assigned +
              " assigned · " +
              response.data.alreadyAssigned +
              " already assigned.",
      });
      if (options.refresh !== false) setRevision((value) => value + 1);
    } catch (error) {
      setFeedback({
        error:
          error.response?.status >= 500
            ? "The request could not be completed. Please try again."
            : (error.response?.data?.details?.[0]?.message ??
              error.response?.data?.message ??
              error.message),
      });
    } finally {
      submitting.current = false;
      setBusy(false);
    }
  }

  return (
    <main className="space-y-5">
      <header className="flex items-center gap-3">
        <ReceiptText aria-hidden="true" />
        <div>
          <h1 className="text-2xl font-bold">Fees management</h1>
          <p className="text-sm">Manage fee structures, student obligations and manual payments.</p>
        </div>
      </header>
      <nav className="flex gap-2" aria-label="Fees management">
        {[
          ["overview", "Overview and reports"],
          ["accounts", "Student fees"],
          ["setup", "Categories and structures"],
        ].map(([id, title]) => (
          <button
            type="button"
            key={id}
            aria-pressed={tab === id}
            className={tab === id ? primary : "rounded-lg border px-4 py-2"}
            onClick={() => setTab(id)}
          >
            {title}
          </button>
        ))}
      </nav>
      {feedback?.error && (
        <p className="rounded-lg border border-red-500 p-3" role="alert">
          {feedback.error}
        </p>
      )}
      {feedback?.success && (
        <p className="rounded-lg border border-teal-500 p-3" role="status">
          {feedback.success}
        </p>
      )}
      {loading ? (
        <p role="status">Loading fees…</p>
      ) : tab === "setup" ? (
        <Setup {...data} submit={submit} busy={busy} />
      ) : tab === "overview" ? (
        <Reports
          classes={data.classes}
          filters={filters}
          setFilters={setFilters}
          totals={totals}
          submit={submit}
          busy={busy}
        />
      ) : (
        <Accounts structures={data.structures} submit={submit} busy={busy} revision={revision} />
      )}
    </main>
  );
}

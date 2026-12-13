import { useEffect, useState } from "react";
import Modal from "./Modal";
import { errorMessage } from "../../services/api";
import { adminService } from "../../services/adminService";

export default function BulkProvisionModal({ isStudent, service, onClose, onComplete }) {
  const [rows, setRows] = useState([{ fullName: "", email: "", identifier: "", phone: "" }]);
  const [result, setResult] = useState(null);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [classes, setClasses] = useState([]);
  const [classId, setClassId] = useState("");
  const [classLoading, setClassLoading] = useState(isStudent);
  const [classError, setClassError] = useState("");
  const [preview, setPreview] = useState(false);
  useEffect(() => {
    if (!isStudent) return;
    let cancelled = false;
    (async () => {
      try {
        const all = []; let page = 1; let pages = 1;
        do {
          const response = await adminService.classes.list({ page, limit: 50, isActive: "true" });
          if (!Array.isArray(response.data?.classes)) throw new Error("Unexpected classes response");
          all.push(...response.data.classes); pages = response.data.pagination?.totalPages ?? 1; page++;
        } while (page <= pages);
        if (!cancelled) setClasses(all);
      } catch (err) { if (!cancelled) setClassError(errorMessage(err)); }
      finally { if (!cancelled) setClassLoading(false); }
    })();
    return () => { cancelled = true; };
  }, [isStudent]);
  const selectedClass = classes.find((item) => item.id === classId);
  const validRows = rows.every((row) => row.fullName.trim() && row.email.trim() && row.identifier.trim());

  const update = (index, field, value) =>
    setRows((current) => current.map((row, i) => (i === index ? { ...row, [field]: value } : row)));
  const submit = async (event) => {
    event.preventDefault();
    setError("");
    if (isStudent && !selectedClass) { setError("Select a class."); return; }
    if (!preview) { setPreview(true); return; }
    setBusy(true);
    const users = rows.map((row) => ({
      fullName: row.fullName.trim(),
      email: row.email.trim(),
      role: isStudent ? "STUDENT" : "TEACHER",
      [isStudent ? "studentNumber" : "employeeId"]: row.identifier.trim(),
      ...(row.phone.trim() ? { phone: row.phone.trim() } : {}),
    }));
    try {
      const response = await service.provisionBulk(users, classId);
      setResult(response.data);
      onComplete();
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Modal
      title={`Bulk add ${isStudent ? "students" : "teachers"}`}
      onClose={busy ? () => {} : onClose}
    >
      <div className="max-h-[70vh] overflow-y-auto">
        {result ? (
          <div className="space-y-3">
            <p className="text-sm font-semibold">
              {result.created} created, {result.failed} failed.
            </p>
            {result.results.map((item) => (
              <div key={item.index} className="rounded-lg bg-slate-50 p-3 text-sm">
                <span className="font-semibold">
                  {rows[item.index]?.email || `Row ${item.index + 1}`}:{" "}
                </span>
                {item.status === "created"
                  ? `Created; email delivery: ${item.emailDelivery || "unknown"}`
                  : `${item.message || "Failed"} (${item.code || "ERROR"})`}
              </div>
            ))}
            <p className="text-xs text-slate-500">
              A failed email delivery does not mean account creation failed. Do not submit created
              accounts again.
            </p>
            <button className="btn-primary w-full" onClick={onClose}>
              Done
            </button>
          </div>
        ) : (
          <form onSubmit={submit} className="space-y-4">
            <p className="text-sm text-slate-500">
              Add up to 100 accounts. Sign-in instructions are sent by email.
            </p>
            {isStudent && <div>
              <label className="text-sm font-semibold" htmlFor="bulk-class">Select Class</label>
              {classLoading ? <p>Loading classes…</p> : classError ? <p role="alert">Could not load classes: {classError}</p> : !classes.length ? <p>No active classes are available.</p> :
                <select id="bulk-class" className="input" required value={classId} disabled={preview} onChange={(e) => setClassId(e.target.value)}>
                  <option value="">Select Class</option>
                  {classes.map((item) => <option key={item.id} value={item.id}>{item.name}{item.division ? ` — ${item.division}` : ""} ({item.academicYear})</option>)}
                </select>}
            </div>}
            {preview && <div className="rounded-lg bg-slate-50 p-3 text-sm"><button type="button" className="float-right text-teal-700" onClick={() => setPreview(false)}>Edit</button><strong>Confirm import:</strong> {rows.length} {isStudent ? "students" : "teachers"}{selectedClass ? ` into ${selectedClass.name}${selectedClass.division ? ` — ${selectedClass.division}` : ""} (${selectedClass.academicYear})` : ""}. Review the rows below before confirming.</div>}
            {rows.map((row, index) => (
              <fieldset key={index} className="space-y-2 rounded-xl border border-slate-200 p-3">
                <div className="flex justify-between text-sm font-semibold">
                  <span>Account {index + 1}</span>
                  {rows.length > 1 && (
                    <button
                      type="button"
                      className="text-rose-600"
                      onClick={() => { setPreview(false); setRows(rows.filter((_, i) => i !== index)); }}
                    >
                      Remove
                    </button>
                  )}
                </div>
                <input
                  className="input"
                  placeholder="Full name"
                  aria-label={`Account ${index + 1} full name`}
                  required
                  value={row.fullName}
                  onChange={(e) => { setPreview(false); update(index, "fullName", e.target.value); }}
                />
                <input
                  className="input"
                  type="email"
                  placeholder="Email"
                  aria-label={`Account ${index + 1} email`}
                  required
                  value={row.email}
                  onChange={(e) => { setPreview(false); update(index, "email", e.target.value); }}
                />
                <input
                  className="input"
                  placeholder={isStudent ? "Student number" : "Employee ID"}
                  aria-label={`Account ${index + 1} identifier`}
                  required
                  value={row.identifier}
                  onChange={(e) => { setPreview(false); update(index, "identifier", e.target.value); }}
                />
                <input
                  className="input"
                  placeholder="Phone (optional)"
                  aria-label={`Account ${index + 1} phone`}
                  value={row.phone}
                  onChange={(e) => { setPreview(false); update(index, "phone", e.target.value); }}
                />
              </fieldset>
            ))}
            {error && <p className="text-sm text-rose-700">{error}</p>}
            <button
              type="button"
              className="btn-secondary w-full"
              disabled={busy || rows.length >= 100}
              onClick={() =>
                (setPreview(false), setRows([...rows, { fullName: "", email: "", identifier: "", phone: "" }]))
              }
            >
              Add another account
            </button>
            <button className="btn-primary w-full" disabled={busy || !validRows || (isStudent && !selectedClass)}>
              {busy
                ? "Creating accountsâ€¦"
                : preview ? `Confirm creation of ${rows.length} account${rows.length === 1 ? "" : "s"}` : `Review ${rows.length} account${rows.length === 1 ? "" : "s"}`}
            </button>
          </form>
        )}
      </div>
    </Modal>
  );
}

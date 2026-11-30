import { useState } from "react";
import Modal from "./Modal";
import { errorMessage } from "../../services/api";

export default function BulkProvisionModal({ isStudent, service, onClose, onComplete }) {
  const [rows, setRows] = useState([{ fullName: "", email: "", identifier: "", phone: "" }]);
  const [result, setResult] = useState(null);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  const update = (index, field, value) =>
    setRows((current) => current.map((row, i) => (i === index ? { ...row, [field]: value } : row)));
  const submit = async (event) => {
    event.preventDefault();
    setError("");
    setBusy(true);
    const users = rows.map((row) => ({
      fullName: row.fullName.trim(),
      email: row.email.trim(),
      role: isStudent ? "STUDENT" : "TEACHER",
      [isStudent ? "studentNumber" : "employeeId"]: row.identifier.trim(),
      ...(row.phone.trim() ? { phone: row.phone.trim() } : {}),
    }));
    try {
      const response = await service.provisionBulk(users);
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
              Add up to 100 accounts. Credentials are sent by the backend email service. Student
              class enrollment can be assigned after creation.
            </p>
            {rows.map((row, index) => (
              <fieldset key={index} className="space-y-2 rounded-xl border border-slate-200 p-3">
                <div className="flex justify-between text-sm font-semibold">
                  <span>Account {index + 1}</span>
                  {rows.length > 1 && (
                    <button
                      type="button"
                      className="text-rose-600"
                      onClick={() => setRows(rows.filter((_, i) => i !== index))}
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
                  onChange={(e) => update(index, "fullName", e.target.value)}
                />
                <input
                  className="input"
                  type="email"
                  placeholder="Email"
                  aria-label={`Account ${index + 1} email`}
                  required
                  value={row.email}
                  onChange={(e) => update(index, "email", e.target.value)}
                />
                <input
                  className="input"
                  placeholder={isStudent ? "Student number" : "Employee ID"}
                  aria-label={`Account ${index + 1} identifier`}
                  required
                  value={row.identifier}
                  onChange={(e) => update(index, "identifier", e.target.value)}
                />
                <input
                  className="input"
                  placeholder="Phone (optional)"
                  aria-label={`Account ${index + 1} phone`}
                  value={row.phone}
                  onChange={(e) => update(index, "phone", e.target.value)}
                />
              </fieldset>
            ))}
            {error && <p className="text-sm text-rose-700">{error}</p>}
            <button
              type="button"
              className="btn-secondary w-full"
              disabled={busy || rows.length >= 100}
              onClick={() =>
                setRows([...rows, { fullName: "", email: "", identifier: "", phone: "" }])
              }
            >
              Add another account
            </button>
            <button className="btn-primary w-full" disabled={busy}>
              {busy
                ? "Creating accounts…"
                : `Create ${rows.length} account${rows.length === 1 ? "" : "s"}`}
            </button>
          </form>
        )}
      </div>
    </Modal>
  );
}

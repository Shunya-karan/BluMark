import { useState } from "react";
import Modal from "../../components/common/Modal";
import { ErrorState } from "../../components/common/DataState";
import { adminService } from "../../services/adminService";
import { errorMessage } from "../../services/api";

const days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];
const newSlot = () => ({ key: crypto.randomUUID(), classSubjectId: "", weekday: "1", startTime: "", endTime: "", room: "" });

export default function BulkTimetableForm({ classId, assignments, onClose, onSaved }) {
  const [rows, setRows] = useState([newSlot()]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  function updateRow(key, field, value) {
    setRows((current) => current.map((row) => row.key === key ? { ...row, [field]: value } : row));
  }

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError("");
    try {
      const slots = rows.map(({ key, ...row }) => ({
        ...row,
        weekday: Number(row.weekday),
        room: row.room.trim() || null,
      }));
      await adminService.timetable.createBulk({ classId, slots });
      onSaved();
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal title="Add timetable slots" closeDisabled={busy} onClose={onClose}>
      <form onSubmit={submit} className="space-y-4">
        {error && <ErrorState message={error} />}
        {assignments.length === 0 && <p className="text-sm">Assign a teacher to a subject for this class before adding slots.</p>}
        <div className="max-h-[55vh] space-y-4 overflow-y-auto pr-1">
          {rows.map((row, index) => (
            <fieldset key={row.key} className="space-y-3 rounded-xl border border-slate-200 p-4" disabled={busy}>
              <legend className="px-1 text-sm font-semibold">Slot {index + 1}</legend>
              <label className="label">Assigned subject and teacher
                <select required className="input mt-1" value={row.classSubjectId} onChange={(e) => updateRow(row.key, "classSubjectId", e.target.value)}>
                  <option value="">Select an assignment</option>
                  {assignments.map((item) => <option key={item.id} value={item.id}>{item.subject.name} — {item.teacher.fullName}</option>)}
                </select>
              </label>
              <label className="label">Day
                <select className="input mt-1" value={row.weekday} onChange={(e) => updateRow(row.key, "weekday", e.target.value)}>
                  {days.map((day, dayIndex) => <option key={day} value={dayIndex + 1}>{day}</option>)}
                </select>
              </label>
              <div className="grid grid-cols-2 gap-3">
                <label className="label">Start time<input required type="time" className="input mt-1" value={row.startTime} onChange={(e) => updateRow(row.key, "startTime", e.target.value)} /></label>
                <label className="label">End time<input required type="time" className="input mt-1" value={row.endTime} onChange={(e) => updateRow(row.key, "endTime", e.target.value)} /></label>
              </div>
              <label className="label">Room<input maxLength={100} className="input mt-1" value={row.room} onChange={(e) => updateRow(row.key, "room", e.target.value)} /></label>
              {rows.length > 1 && <button type="button" className="btn-secondary" onClick={() => setRows((current) => current.filter((item) => item.key !== row.key))}>Remove slot</button>}
            </fieldset>
          ))}
        </div>
        <button type="button" className="btn-secondary w-full" disabled={busy || rows.length >= 100} onClick={() => setRows((current) => [...current, newSlot()])}>Add another slot</button>
        <button className="btn-primary w-full" disabled={busy || assignments.length === 0}>{busy ? "Saving…" : `Save ${rows.length} slot${rows.length === 1 ? "" : "s"}`}</button>
      </form>
    </Modal>
  );
}

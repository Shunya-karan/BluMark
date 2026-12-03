import { useEffect, useState } from "react";
import BulkTimetableForm from "./BulkTimetableForm";
import PageHeader from "../../components/common/PageHeader";
import Modal from "../../components/common/Modal";
import SimpleTable from "../../components/tables/SimpleTable";
import { ErrorState, Loading } from "../../components/common/DataState";
import { adminService } from "../../services/adminService";
import { errorMessage } from "../../services/api";

const days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];
const emptyForm = { classSubjectId: "", weekday: "1", startTime: "", endTime: "", room: "" };
const timeValue = (value) => value ? value.slice(11, 16) : "";

async function listAll(service, key, params = {}) {
  const items = [];
  let page = 1;
  while (true) {
    const response = await service.list({ ...params, page, limit: 100 });
    items.push(...(response.data[key] || []));
    if (page >= (response.data.pagination?.totalPages || 1)) return items;
    page += 1;
  }
}

export default function TimetablePage() {
  const [classes, setClasses] = useState([]);
  const [classId, setClassId] = useState("");
  const [assignments, setAssignments] = useState([]);
  const [slots, setSlots] = useState([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [formError, setFormError] = useState("");
  const [form, setForm] = useState(null);
  const [editing, setEditing] = useState(null);
  const [bulkOpen, setBulkOpen] = useState(false);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    listAll(adminService.classes, "classes", { isActive: "true" })
      .then(setClasses).catch((err) => setError(errorMessage(err)));
  }, []);

  useEffect(() => {
    if (!classId) { setSlots([]); setAssignments([]); return; }
    let cancelled = false;
    setSlots([]);
    setAssignments([]);
    setError("");
    setLoading(true);
    Promise.all([
      listAll(adminService.assignments, "assignments", { classId }),
      adminService.timetable.list(classId),
    ]).then(([items, response]) => {
      if (!cancelled) { setAssignments(items); setSlots(response.data.slots || []); }
    }).catch((err) => { if (!cancelled) setError(errorMessage(err)); })
      .finally(() => { if (!cancelled) setLoading(false); });
    return () => { cancelled = true; };
  }, [classId]);

  function openForm(slot) {
    setEditing(slot?.id || null);
    setFormError("");
    setForm(slot ? {
      classSubjectId: slot.classSubjectId, weekday: String(slot.weekday),
      startTime: timeValue(slot.startTime), endTime: timeValue(slot.endTime), room: slot.room || "",
    } : { ...emptyForm });
  }

  async function save(event) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setFormError("");
    try {
      const payload = { ...form, weekday: Number(form.weekday), room: form.room.trim() || null };
      if (editing) await adminService.timetable.update(editing, payload);
      else await adminService.timetable.create(payload);
      const response = await adminService.timetable.list(classId);
      setSlots(response.data.slots || []);
      setForm(null);
    } catch (err) { setFormError(errorMessage(err)); }
    finally { setBusy(false); }
  }

  return (
    <>
      <PageHeader title="Timetable" description="Manage weekly class schedules and assigned teachers." />
      <div className="card space-y-5">
        <div className="flex flex-wrap items-end gap-4">
          <label className="label">Class
            <select className="input mt-1" value={classId} onChange={(e) => setClassId(e.target.value)}>
              <option value="">Select a class</option>
              {classes.map((item) => <option key={item.id} value={item.id}>{item.name}{item.division ? ` (${item.division})` : ""} — {item.academicYear}</option>)}
            </select>
          </label>
          <button className="btn-primary" disabled={!classId || loading} onClick={() => openForm(null)}>Add timetable slot</button>
          <button className="btn-secondary" disabled={!classId || loading} onClick={() => setBulkOpen(true)}>Add multiple slots</button>
        </div>
        {error && <ErrorState message={error} />}
        {loading ? <Loading /> : classId && <SimpleTable rows={slots} columns={[
          { label: "Day", render: (row) => days[row.weekday - 1] },
          { label: "Time", render: (row) => `${timeValue(row.startTime)} – ${timeValue(row.endTime)}` },
          { label: "Subject", render: (row) => row.classSubject.subject.name },
          { label: "Teacher", render: (row) => row.classSubject.teacher.fullName },
          { label: "Room", render: (row) => row.room || "—" },
          { label: "Actions", render: (row) => <button className="btn-secondary py-1" onClick={() => openForm(row)}>Edit</button> },
        ]} />}
        {classId && !loading && !error && slots.length === 0 && <p>No timetable slots for this class yet.</p>}
      </div>
      {bulkOpen && <BulkTimetableForm classId={classId} assignments={assignments} onClose={() => setBulkOpen(false)} onSaved={async () => {
        setBulkOpen(false);
        try {
          const response = await adminService.timetable.list(classId);
          setSlots(response.data.slots || []);
        } catch (err) { setError(errorMessage(err)); }
      }} />}
      {form && <Modal title={editing ? "Edit timetable slot" : "Add timetable slot"} closeDisabled={busy} onClose={() => setForm(null)}>
        <form onSubmit={save} className="space-y-4">
          {formError && <ErrorState message={formError} />}
          <label className="label">Assigned subject and teacher
            <select required className="input mt-1" value={form.classSubjectId} onChange={(e) => setForm({ ...form, classSubjectId: e.target.value })}>
              <option value="">Select an assignment</option>
              {assignments.map((item) => <option key={item.id} value={item.id}>{item.subject.name} — {item.teacher.fullName}</option>)}
            </select>
          </label>
          {assignments.length === 0 && <p className="text-sm">Assign a teacher to a subject for this class before adding a timetable slot.</p>}
          <label className="label">Day
            <select className="input mt-1" value={form.weekday} onChange={(e) => setForm({ ...form, weekday: e.target.value })}>{days.map((day, index) => <option value={index + 1} key={day}>{day}</option>)}</select>
          </label>
          <div className="grid grid-cols-2 gap-4">
            <label className="label">Start time<input required type="time" className="input mt-1" value={form.startTime} onChange={(e) => setForm({ ...form, startTime: e.target.value })} /></label>
            <label className="label">End time<input required type="time" className="input mt-1" value={form.endTime} onChange={(e) => setForm({ ...form, endTime: e.target.value })} /></label>
          </div>
          <label className="label">Room<input maxLength={100} className="input mt-1" value={form.room} onChange={(e) => setForm({ ...form, room: e.target.value })} /></label>
          <button className="btn-primary w-full" disabled={busy || assignments.length === 0}>{busy ? "Saving…" : "Save timetable"}</button>
        </form>
      </Modal>}
    </>
  );
}

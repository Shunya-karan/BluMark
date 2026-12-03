import { useEffect, useState } from "react";
import PageHeader from "../../components/common/PageHeader";
import SimpleTable from "../../components/tables/SimpleTable";
import Modal from "../../components/common/Modal";
import { Loading, ErrorState } from "../../components/common/DataState";
import { adminService } from "../../services/adminService";
import { errorMessage } from "../../services/api";

export default function DevicesPage() {
  const [tab, setTab] = useState("devices"),
    [rows, setRows] = useState([]),
    [page, setPage] = useState(1),
    [pagination, setPagination] = useState({}),
    [loading, setLoading] = useState(true),
    [error, setError] = useState(""),
    [detail, setDetail] = useState(null),
    [action, setAction] = useState(null),
    [reason, setReason] = useState(""),
    [busy, setBusy] = useState(false);
  const api = tab === "devices" ? adminService.devices : adminService.replacements;
  const load = async () => {
    setLoading(true);
    try {
      const r = await api.list({ page, limit: 50, status: "all" });
      setRows(r.data[tab === "devices" ? "devices" : "requests"] || []);
      setPagination(r.data.pagination || {});
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setLoading(false);
    }
  };
  useEffect(() => {
    load();
  }, [tab, page]);
  const showDetail = async (id) => {
    try {
      const r = await api.get(id);
      setDetail(r.data);
    } catch (e) {
      setError(errorMessage(e));
    }
  };
  const submit = async (event) => {
    event.preventDefault();
    setBusy(true);
    setError("");
    try {
      if (["approve", "reactivate"].includes(action.kind)) await api[action.kind](action.id);
      else await api[action.kind](action.id, { reason: reason.trim() });
      setAction(null);
      window.dispatchEvent(new Event("bluemark:devices-changed"));
      setReason("");
      await load();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  };
  return (
    <>
      <PageHeader
        title="Devices"
        description="Review device registrations and replacement requests."
      />
      <div className="mb-4 flex gap-2">
        <button
          className={tab === "devices" ? "btn-primary" : "btn-secondary"}
          onClick={() => {
            setTab("devices");
            setPage(1);
          }}
        >
          Devices
        </button>
        <button
          className={tab === "replacements" ? "btn-primary" : "btn-secondary"}
          onClick={() => {
            setTab("replacements");
            setPage(1);
          }}
        >
          Replacement requests
        </button>
      </div>
      {error && !action && (
        <div className="mb-4">
          <ErrorState message={error} />
        </div>
      )}
      <div className="card">
        {loading ? (
          <Loading />
        ) : (
          <SimpleTable
            rows={rows}
            columns={[
              { label: "Student", render: (r) => (r.student || r.requester)?.fullName },
              {
                label: "Student ID",
                render: (r) => (r.student || r.requester)?.studentDetails?.studentNumber || "—",
              },
              {
                label: "Class",
                render: (r) => {
                  const enrollments = (r.student || r.requester)?.enrollments || [];
                  return (
                    enrollments
                      .map(({ schoolClass }) =>
                        schoolClass.division
                          ? `${schoolClass.name} (${schoolClass.division})`
                          : schoolClass.name
                      )
                      .join(", ") || "—"
                  );
                },
              },
              {
                label: "Identifier",
                render: (r) => r.deviceIdentifier || r.releasedIdentifier || r.requestedDeviceIdentifier,
              },
              { label: "Status", key: "status" },
              {
                label: "Actions",
                render: (r) => (
                  <select
                    aria-label={`Actions for ${(r.student || r.requester)?.fullName || "device"}`}
                    className="input w-auto"
                    value=""
                    disabled={busy}
                    onChange={(event) => {
                      const kind = event.target.value;
                      setError("");
                      setReason("");
                      if (kind === "details") showDetail(r.id);
                      else setAction({ id: r.id, kind });
                    }}
                  >
                    <option value="" disabled>Actions</option>
                    <option value="details">View details</option>
                    {r.status === "PENDING" && <option value="approve">Approve</option>}
                    {r.status === "PENDING" && <option value="reject">Reject</option>}
                    {tab === "devices" && r.status === "ACTIVE" && <option value="revoke">Revoke</option>}
                    {tab === "devices" && r.status === "REVOKED" && <option value="reactivate">Reactivate</option>}
                    {tab === "devices" && ["REVOKED", "REJECTED"].includes(r.status) && (
                      <option value="release">Release for registration</option>
                    )}
                  </select>
                ),
              },
            ]}
          />
        )}
        <div className="mt-4 flex items-center gap-3 text-sm">
          <button className="btn-secondary" disabled={page <= 1} onClick={() => setPage(page - 1)}>
            Previous
          </button>
          <span>
            Page {page} of {pagination.totalPages || 1}
          </span>
          <button
            className="btn-secondary"
            disabled={!pagination.hasNextPage}
            onClick={() => setPage(page + 1)}
          >
            Next
          </button>
        </div>
      </div>
      {detail && (
        <Modal title="Device details" onClose={() => setDetail(null)}>
          <div className="space-y-2 text-sm">
            <p>Student: {(detail.student || detail.requester)?.fullName || "—"}</p>
            <p>
              Student ID:{" "}
              {(detail.student || detail.requester)?.studentDetails?.studentNumber || "—"}
            </p>
            <p>
              Class:{" "}
              {(detail.student || detail.requester)?.enrollments
                ?.map(({ schoolClass }) =>
                  schoolClass.division
                    ? `${schoolClass.name} (${schoolClass.division})`
                    : schoolClass.name
                )
                .join(", ") || "—"}
            </p>
            <p>Status: {detail.status}</p>
            <p>Identifier: {detail.deviceIdentifier || detail.releasedIdentifier || detail.requestedDeviceIdentifier}</p>
            <p>Reason: {detail.reason || detail.rejectionReason || "—"}</p>
            <p>
              Reviewed: {detail.reviewedAt ? new Date(detail.reviewedAt).toLocaleString() : "—"}
            </p>
          </div>
        </Modal>
      )}
      {action && (
        <Modal
          title={`${action.kind[0].toUpperCase()}${action.kind.slice(1)} ${tab === "devices" ? "device" : "request"}`}
          onClose={() => !busy && setAction(null)}
        >
          <form onSubmit={submit} className="space-y-4">
            <p className="text-sm">
              {action.kind === "release"
                ? "The same student or another student can register this phone and request approval. Previous attendance stays linked to the original student."
                : action.kind === "reactivate"
                  ? "Restore attendance access on this phone for its current student."
                  : "Confirm this action for the selected registration or request."}
            </p>
            {["release", "reject", "revoke"].includes(action.kind) && (
              <label className="label">
                Reason
                <textarea
                  required
                  minLength={3}
                  maxLength={500}
                  className="input mt-1"
                  value={reason}
                  onChange={(e) => setReason(e.target.value)}
                />
              </label>
            )}
            {error && <ErrorState message={error} />}
            <button disabled={busy} className="btn-primary w-full">
              {busy ? "Saving…" : "Confirm"}
            </button>
          </form>
        </Modal>
      )}
    </>
  );
}

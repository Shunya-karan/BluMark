import Modal from "../../../components/common/Modal";

export default function FeeConfirmDialog({
  title,
  description,
  notice,
  confirmLabel = "Confirm",
  cancelLabel = "Cancel",
  tone = "primary",
  busy = false,
  error = "",
  onConfirm,
  onClose,
}) {
  return (
    <Modal title={title} onClose={onClose} closeDisabled={busy}>
      <div className="space-y-4">
        {description && <p className="text-sm leading-relaxed text-[var(--text)]">{description}</p>}
        {notice && (
          <div className="fee-alert-info rounded-xl p-3 text-xs leading-relaxed">{notice}</div>
        )}
        {error && (
          <div role="alert" className="fee-alert-danger rounded-xl p-3 text-sm">
            {error}
          </div>
        )}
        <div className="flex flex-wrap justify-end gap-2 pt-2">
          <button type="button" className="btn-secondary" disabled={busy} onClick={onClose}>
            {cancelLabel}
          </button>
          <button
            type="button"
            disabled={busy}
            onClick={onConfirm}
            className={
              tone === "danger" ? "btn bg-rose-600 text-white hover:bg-rose-700" : "btn-primary"
            }
          >
            {busy ? "Processing…" : confirmLabel}
          </button>
        </div>
      </div>
    </Modal>
  );
}

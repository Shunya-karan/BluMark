import { useEffect, useRef, useId } from "react";
import { X } from "lucide-react";
const DIALOG_WIDTH = {
  md: "w-[min(32rem,94vw)]",
  lg: "w-[min(48rem,94vw)]",
  xl: "w-[min(60rem,95vw)]",
};

const CONTENT_MAX_WIDTH = {
  md: "max-w-lg",
  lg: "max-w-3xl",
  xl: "max-w-5xl",
};

export default function Modal({
  title,
  subtitle,
  children,
  onClose,
  closeDisabled = false,
  size = "md",
}) {
  const dialog = useRef(null);
  const titleId = useId();
  useEffect(() => {
    const element = dialog.current;
    element.showModal();
    return () => element.close();
  }, []);
  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      onCancel={(e) => {
        e.preventDefault();
        if (!closeDisabled) onClose();
      }}
      className={`m-auto max-h-[92dvh] ${DIALOG_WIDTH[size] || DIALOG_WIDTH.md} overflow-y-auto rounded-2xl border border-slate-200 p-0 backdrop:bg-slate-950/60`}
    >
      <div
        className={`w-full ${CONTENT_MAX_WIDTH[size] || CONTENT_MAX_WIDTH.md} rounded-2xl bg-white p-6 shadow-2xl`}
      >
        <div className="mb-5 flex items-start justify-between gap-4">
          <div className="min-w-0">
            <h2 id={titleId} className="text-lg font-bold text-ink">
              {title}
            </h2>
            {subtitle && <p className="mt-0.5 text-sm text-slate-500">{subtitle}</p>}
          </div>
          <button
            type="button"
            aria-label="Close dialog"
            disabled={closeDisabled}
            onClick={onClose}
            className="shrink-0 rounded-lg p-1.5 text-[var(--muted)] hover:bg-[var(--canvas)] hover:text-[var(--text)] disabled:cursor-not-allowed disabled:opacity-40"
          >
            <X size={20} />
          </button>
        </div>
        {children}
      </div>
    </dialog>
  );
}

import { useEffect, useRef, useId } from "react";
import { X } from "lucide-react";
export default function Modal({ title, children, onClose, closeDisabled = false }) {
  const dialog = useRef(null);
  const titleId = useId();
  useEffect(() => {
    const element = dialog.current;
    element.showModal();
    return () => element.close();
  }, []);
  return (
    <dialog ref={dialog} aria-labelledby={titleId} onCancel={e=>{e.preventDefault(); if(!closeDisabled) onClose();}} className="m-auto max-h-[90dvh] w-[min(32rem,94vw)] overflow-y-auto rounded-2xl p-0 backdrop:bg-slate-950/50">
      <div className="w-full max-w-lg rounded-2xl bg-white p-6 shadow-2xl">
        <div className="mb-5 flex items-center justify-between">
          <h2 id={titleId} className="font-bold text-ink">{title}</h2>
          <button
            type="button"
            aria-label="Close dialog"
            disabled={closeDisabled}
            onClick={onClose}
            className="rounded-lg p-1 text-slate-400 hover:bg-slate-100 disabled:cursor-not-allowed disabled:opacity-40"
          >
            <X size={20} />
          </button>
        </div>
        {children}
      </div>
    </dialog>
  );
}

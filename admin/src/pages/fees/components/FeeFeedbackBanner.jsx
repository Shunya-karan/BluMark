import { AlertCircle, CheckCircle2, X } from "lucide-react";

export default function FeeFeedbackBanner({ feedback, onDismiss }) {
  if (!feedback?.error && !feedback?.success) return null;
  const isError = Boolean(feedback.error);
  return (
    <div
      role={isError ? "alert" : "status"}
      className={`flex items-start justify-between gap-3 rounded-xl px-4 py-3 text-sm ${
        isError ? "fee-alert-danger" : "fee-alert-success"
      }`}
    >
      <div className="flex items-start gap-2.5">
        {isError ? (
          <AlertCircle size={18} className="mt-0.5 shrink-0" />
        ) : (
          <CheckCircle2 size={18} className="mt-0.5 shrink-0" />
        )}
        <span>{feedback.error || feedback.success}</span>
      </div>
      {onDismiss && (
        <button
          type="button"
          aria-label="Dismiss message"
          onClick={onDismiss}
          className="rounded-md p-0.5 opacity-75 hover:opacity-100"
        >
          <X size={16} />
        </button>
      )}
    </div>
  );
}

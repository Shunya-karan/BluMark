import { ChevronLeft, ChevronRight } from "lucide-react";

export default function FeePagination({
  page = 1,
  limit = 20,
  total = 0,
  hasMore = false,
  onPageChange,
}) {
  if (total === 0 && page === 1) return null;
  const totalPages = Math.max(1, Math.ceil(total / limit));
  const start = total === 0 ? 0 : (page - 1) * limit + 1;
  const end = Math.min(total, page * limit);

  return (
    <div className="mt-4 flex flex-wrap items-center justify-between gap-3 border-t border-[var(--line)] pt-4 text-sm">
      <p className="text-[var(--muted)] tabular-nums">
        Showing <strong className="text-[var(--text)]">{start}</strong>–
        <strong className="text-[var(--text)]">{end}</strong> of{" "}
        <strong className="text-[var(--text)]">{total}</strong>
      </p>
      <div className="flex items-center gap-2">
        <button
          type="button"
          className="btn-secondary px-3 py-1.5 text-xs"
          disabled={page <= 1}
          onClick={() => onPageChange(page - 1)}
        >
          <ChevronLeft size={15} />
          Previous
        </button>
        <span className="px-2 text-xs font-medium text-[var(--muted)] tabular-nums">
          Page {page} of {totalPages}
        </span>
        <button
          type="button"
          className="btn-secondary px-3 py-1.5 text-xs"
          disabled={!hasMore && page >= totalPages}
          onClick={() => onPageChange(page + 1)}
        >
          Next
          <ChevronRight size={15} />
        </button>
      </div>
    </div>
  );
}

import { enumLabel } from "../utils/feeFormatters";

const TONE_MAP = {
  PAID: "fee-badge-success",
  CONFIRMED: "fee-badge-success",
  PUBLISHED: "fee-badge-success",
  ACTIVE: "fee-badge-success",

  OVERDUE: "fee-badge-danger",
  REVERSED: "fee-badge-danger",
  VOID: "fee-badge-danger",

  PARTIALLY_PAID: "fee-badge-warning",
  PENDING_CLEARANCE: "fee-badge-warning",
  UNPAID: "fee-badge-warning",

  UPCOMING: "fee-badge-info",
  DRAFT: "fee-badge-info",

  UNASSIGNED: "fee-badge-neutral",
  ARCHIVED: "fee-badge-neutral",
  INACTIVE: "fee-badge-neutral",
};

export default function FeeBadge({ status, label, className = "" }) {
  const key = String(status || "").toUpperCase();
  const tone = TONE_MAP[key] || "fee-badge-neutral";
  return <span className={`fee-badge ${tone} ${className}`}>{label ?? enumLabel(key)}</span>;
}

const INR_FORMATTER = new Intl.NumberFormat("en-IN", {
  style: "currency",
  currency: "INR",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const SHORT_DATE_FORMATTER = new Intl.DateTimeFormat("en-IN", {
  day: "2-digit",
  month: "short",
  year: "numeric",
  timeZone: "UTC",
});

const MONTH_FORMATTER = new Intl.DateTimeFormat("en-IN", {
  month: "short",
  year: "2-digit",
  timeZone: "UTC",
});

export function formatInrMinor(minor = 0, currency = "INR") {
  const num = Number(minor || 0);
  if (currency === "INR") {
    return INR_FORMATTER.format(num / 100);
  }
  return new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency,
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(num / 100);
}

export function formatCompactInr(minor = 0) {
  const rupees = Number(minor || 0) / 100;
  if (Math.abs(rupees) >= 10_000_000) {
    return `₹${(rupees / 10_000_000).toFixed(2)}Cr`;
  }
  if (Math.abs(rupees) >= 100_000) {
    return `₹${(rupees / 100_000).toFixed(2)}L`;
  }
  if (Math.abs(rupees) >= 1_000) {
    return `₹${(rupees / 1_000).toFixed(1)}k`;
  }
  return `₹${rupees.toFixed(0)}`;
}

export function rupeesToMinor(raw, { allowZero = false } = {}) {
  const trimmed = String(raw ?? "").trim();
  if (!trimmed) {
    if (allowZero) return 0;
    throw new Error("Enter an amount in rupees.");
  }
  if (!/^\d{1,8}(\.\d{1,2})?$/.test(trimmed)) {
    throw new Error("Enter an amount in rupees with at most two decimal places.");
  }
  const [whole, decimal = ""] = trimmed.split(".");
  const amount = Number(whole) * 100 + Number(decimal.padEnd(2, "0"));
  if (amount === 0 && allowZero) return 0;
  if (!Number.isSafeInteger(amount) || amount < 1 || amount > 2_147_483_647) {
    throw new Error("Enter a positive amount within the permitted range (up to ₹2,14,74,836.47).");
  }
  return amount;
}

export function minorToRupeesInput(minor) {
  if (minor === null || minor === undefined) return "";
  const num = Number(minor);
  if (!Number.isFinite(num)) return "";
  return (num / 100).toFixed(2).replace(/\.00$/, "");
}

export function todayKolkata() {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Kolkata" }).format(new Date());
}

export function addDaysIso(isoDate, days) {
  const [y, m, d] = isoDate.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + days));
  return dt.toISOString().slice(0, 10);
}

export function formatCalendarDate(value) {
  if (!value) return "—";
  const str = String(value);
  const match = str.match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!match) return str;
  const [, y, m, d] = match;
  return SHORT_DATE_FORMATTER.format(new Date(Date.UTC(Number(y), Number(m) - 1, Number(d))));
}

export function formatMonthKey(monthKey) {
  if (!monthKey) return "—";
  const match = String(monthKey).match(/^(\d{4})-(\d{2})/);
  if (!match) return monthKey;
  const [, y, m] = match;
  return MONTH_FORMATTER.format(new Date(Date.UTC(Number(y), Number(m) - 1, 1)));
}

export function formatTimestamp(value) {
  if (!value) return "—";
  return new Intl.DateTimeFormat("en-IN", {
    dateStyle: "medium",
    timeStyle: "short",
    hour12: { 12: true, 24: false }[localStorage.getItem("blumark-clock")],
  }).format(new Date(value));
}

export function enumLabel(value) {
  if (!value) return "—";
  const map = {
    PAID: "Paid",
    PARTIALLY_PAID: "Partially paid",
    UNPAID: "Unpaid",
    UNASSIGNED: "Unassigned",
    OVERDUE: "Overdue",
    UPCOMING: "Upcoming",
    PENDING_CLEARANCE: "Pending clearance",
    CONFIRMED: "Confirmed",
    REVERSED: "Reversed",
    DRAFT: "Draft",
    PUBLISHED: "Published",
    ARCHIVED: "Archived",
    CASH: "Cash",
    UPI: "UPI",
    BANK_TRANSFER: "Bank transfer",
    CHEQUE: "Cheque",
    DEMAND_DRAFT: "Demand draft",
    OTHER: "Other",
    SCHOLARSHIP: "Scholarship",
    DISCOUNT: "Discount",
    CONCESSION: "Concession",
    WAIVER: "Waiver",
    CHARGE: "Charge",
  };
  return (
    map[value] ||
    String(value)
      .replaceAll("_", " ")
      .toLowerCase()
      .replace(/^./, (c) => c.toUpperCase())
  );
}

export function downloadBlob(blob, filename) {
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function feeErrorMessage(error) {
  if (!error) return "Something went wrong. Please try again.";
  const status = error.response?.status;
  if (status >= 500) {
    return "The request could not be completed. Please try again.";
  }
  return (
    error.response?.data?.details?.[0]?.message ||
    error.response?.data?.message ||
    error.message ||
    "Something went wrong. Please try again."
  );
}

export function distributeInstallments(totalMinor, count) {
  if (count <= 0) return [];
  const base = Math.floor(totalMinor / count);
  const remainder = totalMinor - base * count;
  return Array.from({ length: count }, (_, idx) => (idx === count - 1 ? base + remainder : base));
}

export const PAYMENT_METHODS = [
  { value: "CASH", label: "Cash", requiresReference: false },
  { value: "UPI", label: "UPI", requiresReference: true },
  { value: "BANK_TRANSFER", label: "Bank transfer", requiresReference: true },
  { value: "CHEQUE", label: "Cheque", requiresReference: true },
  { value: "DEMAND_DRAFT", label: "Demand draft", requiresReference: true },
  { value: "OTHER", label: "Other", requiresReference: false },
];

export const PAYMENT_METHOD_REQUIRES_REF = new Set([
  "UPI",
  "BANK_TRANSFER",
  "CHEQUE",
  "DEMAND_DRAFT",
]);

export const ADJUSTMENT_KINDS = [
  { value: "SCHOLARSHIP", label: "Scholarship (-)" },
  { value: "DISCOUNT", label: "Discount (-)" },
  { value: "CONCESSION", label: "Concession (-)" },
  { value: "WAIVER", label: "Waiver (-)" },
  { value: "CHARGE", label: "Additional charge (+)" },
];

export function reminderFeedback(studentName, response) {
  const delivery = response?.data?.emailDelivery;
  if (delivery === "sent") {
    return { success: `Fee reminder sent to ${studentName} (in-app & email).` };
  }
  if (delivery === "failed") {
    return {
      success: `In-app reminder sent to ${studentName}, but email delivery failed. Check email settings.`,
    };
  }
  return { success: `In-app fee reminder sent to ${studentName}.` };
}

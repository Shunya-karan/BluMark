import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { formatCompactInr, formatInrMinor, formatMonthKey } from "../utils/feeFormatters";

const tooltipStyle = {
  backgroundColor: "var(--surface)",
  border: "1px solid var(--line)",
  borderRadius: "0.5rem",
  color: "var(--text)",
  fontSize: "0.8125rem",
};

export function StudentStatusDonut({ summary }) {
  const paid = Number(summary?.paidStudents || 0);
  const partial = Number(summary?.partialStudents || 0);
  const unpaid = Number(summary?.unpaidStudents || 0);
  const total = paid + partial + unpaid;

  if (total === 0) {
    return (
      <div className="flex h-[240px] items-center justify-center text-sm text-[var(--muted)]">
        No assigned students for this filter yet.
      </div>
    );
  }

  const data = [
    { name: "Paid", value: paid, color: "#15803d" },
    { name: "Partially paid", value: partial, color: "#d97706" },
    { name: "Unpaid", value: unpaid, color: "#dc2626" },
  ].filter((d) => d.value > 0);

  return (
    <ResponsiveContainer width="100%" height={240}>
      <PieChart>
        <Pie
          data={data}
          dataKey="value"
          nameKey="name"
          innerRadius={56}
          outerRadius={84}
          paddingAngle={3}
        >
          {data.map((entry) => (
            <Cell key={entry.name} fill={entry.color} />
          ))}
        </Pie>
        <Tooltip contentStyle={tooltipStyle} />
        <Legend wrapperStyle={{ fontSize: "12px" }} />
      </PieChart>
    </ResponsiveContainer>
  );
}

export function ClassCollectionChart({ classBreakdown = [] }) {
  if (!classBreakdown.length) {
    return (
      <div className="flex h-[260px] items-center justify-center text-sm text-[var(--muted)]">
        No class-level fee assignments match the selected filter.
      </div>
    );
  }

  const data = classBreakdown.slice(0, 10).map((row) => ({
    name: row.className || "Class",
    Collected: Number(row.paidMinor || 0),
    Outstanding: Number(row.outstandingMinor || 0),
  }));

  return (
    <ResponsiveContainer width="100%" height={260}>
      <BarChart data={data} margin={{ top: 8, right: 12, left: 4, bottom: 8 }}>
        <CartesianGrid strokeDasharray="3 3" stroke="var(--line)" vertical={false} />
        <XAxis
          dataKey="name"
          tick={{ fill: "var(--muted)", fontSize: 12 }}
          axisLine={{ stroke: "var(--line)" }}
          tickLine={false}
        />
        <YAxis
          tickFormatter={(v) => formatCompactInr(v)}
          tick={{ fill: "var(--muted)", fontSize: 12 }}
          axisLine={false}
          tickLine={false}
        />
        <Tooltip
          contentStyle={tooltipStyle}
          formatter={(value, name) => [formatInrMinor(value), name]}
        />
        <Legend wrapperStyle={{ fontSize: "12px" }} />
        <Bar dataKey="Collected" fill="#0d9488" radius={[4, 4, 0, 0]} />
        <Bar dataKey="Outstanding" fill="#f59e0b" radius={[4, 4, 0, 0]} />
      </BarChart>
    </ResponsiveContainer>
  );
}

export function MonthlyCollectionChart({ monthlyCollections = [] }) {
  if (!monthlyCollections.length) {
    return (
      <div className="flex h-[240px] items-center justify-center text-sm text-[var(--muted)]">
        No confirmed payments recorded yet for monthly collection history.
      </div>
    );
  }

  const data = monthlyCollections.map((row) => ({
    month: formatMonthKey(row.month),
    Collected: Number(row.collectedMinor || 0),
    Payments: Number(row.paymentCount || 0),
  }));

  return (
    <ResponsiveContainer width="100%" height={240}>
      <BarChart data={data} margin={{ top: 8, right: 12, left: 4, bottom: 8 }}>
        <CartesianGrid strokeDasharray="3 3" stroke="var(--line)" vertical={false} />
        <XAxis
          dataKey="month"
          tick={{ fill: "var(--muted)", fontSize: 12 }}
          axisLine={{ stroke: "var(--line)" }}
          tickLine={false}
        />
        <YAxis
          tickFormatter={(v) => formatCompactInr(v)}
          tick={{ fill: "var(--muted)", fontSize: 12 }}
          axisLine={false}
          tickLine={false}
        />
        <Tooltip
          contentStyle={tooltipStyle}
          formatter={(value) => [formatInrMinor(value), "Confirmed collections"]}
        />
        <Bar dataKey="Collected" fill="#086c70" radius={[4, 4, 0, 0]} />
      </BarChart>
    </ResponsiveContainer>
  );
}

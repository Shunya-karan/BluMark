// Uses the same unweighted attended/total counts as the student summary.
export function attendanceInsight(attended, total, targetPercent, criticalGap = 10, warningMisses = 1) {
  if (!Number.isInteger(total) || !Number.isInteger(attended) || attended < 0 || attended > total || targetPercent <= 0 || targetPercent > 100) throw new Error("Invalid attendance inputs");
  const target = targetPercent / 100;
  const percentage = total ? Number((100 * attended / total).toFixed(2)) : null;
  if (!total) return { attendancePercentage: null, risk: "INSUFFICIENT_DATA", requiredSessions: null, safeAbsences: null, afterAttending: null, afterMissing: null };
  const below = attended * 100 < targetPercent * total;
  const requiredSessions = !below ? 0 : target === 1 ? null : Math.max(0, Math.ceil((target * total - attended - 1e-10) / (1 - target)));
  const safeAbsences = below ? 0 : Math.max(0, Math.floor((attended / target - total) + 1e-10));
  const risk = below ? (targetPercent - 100 * attended / total >= criticalGap ? "CRITICAL" : "AT_RISK") : (safeAbsences < warningMisses ? "WARNING" : "ON_TRACK");
  return { attendancePercentage: percentage, risk, requiredSessions, safeAbsences, afterAttending: Number((100 * (attended + 1) / (total + 1)).toFixed(2)), afterMissing: Number((100 * attended / (total + 1)).toFixed(2)) };
}
export function insightPolicy(env = process.env) {
  const value = (name, fallback, min, max) => { const n = Number(env[name] ?? fallback); if (!Number.isFinite(n) || n < min || n > max) throw new Error("Invalid " + name); return n; };
  return { targetPercent: value("ATTENDANCE_INSIGHT_TARGET_PERCENT", 75, 0.01, 100), criticalGap: value("ATTENDANCE_INSIGHT_CRITICAL_GAP", 10, 0.01, 100), warningMisses: value("ATTENDANCE_INSIGHT_WARNING_MISSES", 1, 1, 100) };
}

export function resolveInsightPolicy(defaults, institution) {
  return {
    targetPercent: Number(institution?.attendanceTargetPercent ?? defaults.targetPercent),
    criticalGap: Number(institution?.attendanceCriticalGap ?? defaults.criticalGap),
    warningMisses: institution?.attendanceWarningMisses ?? defaults.warningMisses,
    targetSource: institution?.attendanceTargetPercent == null ? "DEFAULT" : "INSTITUTION",
  };
}

export function attendanceRiskAlert(previous, next) {
  if (previous === next || next === "INSUFFICIENT_DATA") return null;
  if (next === "CRITICAL") return "Critical attendance";
  if (next === "AT_RISK" && previous !== "CRITICAL") return "Attendance below target";
  if (next === "WARNING" && !["CRITICAL", "AT_RISK"].includes(previous)) return "Attendance warning";
  if (next === "ON_TRACK" && ["CRITICAL", "AT_RISK", "WARNING"].includes(previous)) return "Attendance back on track";
  return null;
}

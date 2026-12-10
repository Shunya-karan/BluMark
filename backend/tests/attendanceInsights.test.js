import { describe, it, expect } from "vitest";
import { attendanceInsight, insightPolicy } from "../src/modules/students/attendanceInsights.js";
describe("attendance insights", () => {
  it("handles no sessions", () => expect(attendanceInsight(0, 0, 75)).toMatchObject({ risk: "INSUFFICIENT_DATA", attendancePercentage: null, requiredSessions: null }));
  it("handles risk thresholds and safe absences", () => {
    expect(attendanceInsight(0, 1, 75)).toMatchObject({ risk: "CRITICAL", requiredSessions: 3, safeAbsences: 0 });
    expect(attendanceInsight(3, 4, 75)).toMatchObject({ risk: "WARNING", requiredSessions: 0, safeAbsences: 0 });
    expect(attendanceInsight(9, 10, 75)).toMatchObject({ risk: "ON_TRACK", safeAbsences: 2 });
    expect(attendanceInsight(7, 10, 75)).toMatchObject({ risk: "AT_RISK", requiredSessions: 2 });
  });
  it("handles perfect attendance and a 100 percent target", () => {
    expect(attendanceInsight(5, 5, 100)).toMatchObject({ risk: "WARNING", afterAttending: 100, afterMissing: 83.33 });
    expect(attendanceInsight(4, 5, 100).requiredSessions).toBeNull();
  });
  it("supports configured policies and rejects invalid values", () => {
    expect(insightPolicy({ ATTENDANCE_INSIGHT_TARGET_PERCENT: "80" }).targetPercent).toBe(80);
    expect(() => insightPolicy({ ATTENDANCE_INSIGHT_TARGET_PERCENT: "0" })).toThrow();
    expect(() => attendanceInsight(3, 2, 75)).toThrow();
  });
});
